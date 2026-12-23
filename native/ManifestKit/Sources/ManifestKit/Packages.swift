import Foundation
import Observation

public struct LedgerItem: Codable, Equatable, Sendable {
    public let key, orderId, seller, name, set, condition, finish: String
    public let qty: Int
    public let price: Double
    public let date, tracking, line: String
}

public struct Package: Decodable, Equatable, Sendable {
    public let gk, orderId, seller, date, tracking: String
    public let items: [LedgerItem]
    /// The lines Find and Showing took out of this card, from the bundle's filterPackages. 0 on a package that lost none.
    public let hiddenByFilters: Int

    private enum CodingKeys: String, CodingKey { case gk, orderId, seller, date, tracking, items, hiddenByFilters }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gk = try c.decode(String.self, forKey: .gk)
        orderId = try c.decode(String.self, forKey: .orderId)
        seller = try c.decode(String.self, forKey: .seller)
        date = try c.decode(String.self, forKey: .date)
        tracking = try c.decode(String.self, forKey: .tracking)
        items = try c.decode([LedgerItem].self, forKey: .items)
        hiddenByFilters = try c.decodeIfPresent(Int.self, forKey: .hiddenByFilters) ?? 0
    }
}

/// The lost-mail warning of one package: the bundle's lostMail (lost-mail-flags-use-order-date).
public struct LostFlag: Equatable, Sendable {
    public enum Tier: String, Sendable {
        case maybe, deadline
        /// The shared/tokens.json name it paints with (src/app.jsx PackageCard).
        public var token: String { self == .maybe ? "amber" : "red" }
    }
    public let tier: Tier
    public let days: Int
}

/// One run of the card's date line. `token` is nil for the line's own ink.
public struct DateRun: Equatable, Sendable {
    public let text: String
    public var token: String?
    public var bold = false
}

/// Rows for the Packages view: the rules engine over the ledger store
/// (rules-run-in-javascriptcore). It holds no key (the-token-is-a-credential).
@MainActor @Observable
public final class PackagesModel {
    @ObservationIgnored private let engine: RulesEngine
    @ObservationIgnored private let store: LedgerStore
    /// Showing and "Keep typing", shared with the Tally and the Ledger tab's View group.
    @ObservationIgnored public let options: ViewOptions
    /// The cards the list shows: the sorted packages, cut down by Find and Showing.
    public private(set) var rows: [Package] = []
    /// Open or closed, per listed card (src/app.jsx PackageCard `useState(!done)`): seeded by `seedOpen`, then changed
    /// only by a tap, so the check-in that completes a card leaves it open (no-layout-shift-under-pointer).
    private var opened: [String: Bool] = [:]
    /// The lost-mail flag of each listed card that shows one: nothing for a card that is done or stamped.
    public private(set) var lostFlags: [String: LostFlag] = [:]
    /// The bundle's lostMail per package, read with the list. `lostFlags` cuts it down.
    @ObservationIgnored private var lost: [String: LostFlag] = [:]
    /// The bundle's trackState per package.
    private var tracks: [String: String] = [:]
    @ObservationIgnored private var stampedKeys: Set<String> = []
    /// Sorted by (src/app.jsx `sortBy`), saved in ledger.json.
    public private(set) var sort: PackageSort = .newest
    /// The packages the last order was worked out for, and that order: the web's `packageOrder` memo.
    @ObservationIgnored private var order: (packages: [Package], sort: PackageSort, sorted: String)?
    /// Orders from as the list on screen was last read with. nil before the first read.
    @ObservationIgnored private var applied: DateFilter?
    /// The Find query (src/app.jsx `query`). It is not saved (saved-state-shape).
    public private(set) var query = ""
    /// The packages that draw their whole order whatever Find and Showing say (src/app.jsx `revealed`). A new query ends them.
    public private(set) var revealed: Set<String> = []
    /// Whether the ledger holds any item. The Find pill is drawn only then.
    public private(set) var hasItems = false
    /// The sorted packages the cards are cut from, as JSON: the live ones, or the stamped ones under the stamped filter.
    @ObservationIgnored private var source = "[]"
    /// The same packages, whole, for finding the package of a line or a card that Find has dropped.
    @ObservationIgnored private var sourceRows: [Package] = []
    /// Lines checked in under this filter context: Showing keeps them listed (src/app.jsx `sticky`). A new query, a Showing
    /// change, the stamped filter and viewOpened() end them. A load keeps them.
    @ObservationIgnored private var sticky: Set<String> = []
    /// Moved by each refilter() and each load that lands. A listing that finds it moved after its awaits is out of date.
    @ObservationIgnored private var filterEpoch = 0
    /// Moves by one after each saved press that adds copies while Find holds a query and "Keep typing" is on. The Find pill
    /// takes focus on each move (find-refocus-after-check-in).
    public private(set) var refocusRequest = 0
    /// True while the Find pill holds the keys. The screen mirrors it in. A check-in refocuses only when it was true when the
    /// press saves, so keys put away with Return stay away (find-refocus-after-check-in).
    public var findHoldsKeys = false
    /// The figures of the cards Find or Showing cut down, per gk. `pills`, `bars`, `gots` and `refundPills` stay whole, as Card in
    /// Hand reads them.
    private var narrowed: [String: CardFigures] = [:]
    /// Every live package, whatever the stamped filter: the groupPackages of LiveItems.of, so canceled and refunded
    /// packages are out. Card in Hand reads it, not `rows` (stamped-filter-on-the-pipeline).
    public private(set) var liveRows: [Package] = []
    public private(set) var received: [String: Int] = [:]
    /// The counts the last `load()` that reached its end drew the rows from. Only `load()` sets it, so a check-in after
    /// a read that failed early cannot hide the drift from `catchUp`. A read that fails inside `refresh` still sets it
    /// (debt `native-packages-labels-stay-after-failed-refresh`).
    private var loadedReceived: [String: Int] = [:]
    /// "N of M" per item key, from the bundle's countLabel.
    public private(set) var labels: [String: String] = [:]
    /// Whether each item key is fully in, from the bundle's isDone.
    public private(set) var done: [String: Bool] = [:]
    /// Per package gk, from the bundle's packagePill: no entry when no copy is owed.
    public private(set) var pills: [String: String] = [:]
    /// Per package gk, copies in over copies owed (the bundle's totalsOf): an entry only while some but not all are in.
    public private(set) var bars: [String: Double] = [:]
    /// Per item key of a line with more than one copy, from the bundle's gotQty: "got/qty". No entry for a one-copy line.
    public private(set) var readouts: [String: String] = [:]
    /// Per item key, from the bundle's itemDetail.
    public private(set) var details: [String: String] = [:]
    /// Per package gk, from the bundle's tcgplayerOrderUrl.
    public private(set) var orderLinks: [String: URL] = [:]
    /// Set when the last check-in or stamp write could not be saved; nil after one that was.
    public private(set) var checkInError: String?
    /// The stored stamps, group key to record, tombstones included.
    public private(set) var stamps: [String: [String: Any]] = [:]
    /// The live stamps (the bundle's hasStamp) among the packages before the refund exclusion, canceled orders left out:
    /// the stamped cell's count (stamped-filter-on-the-pipeline).
    public private(set) var stampedCount = 0
    /// The stamped filter. Not saved: it starts off, and turns itself off once no stamp is left to list.
    public private(set) var showStamped = false
    /// Per stamped package gk, from the bundle's stampBandText.
    public private(set) var bands: [String: String] = [:]
    /// Per refunded package gk, from the bundle's refundedPill: no entry when no copy is owed.
    public private(set) var refundPills: [String: String] = [:]
    /// The bundle's STAMP_KINDS, in its order.
    public private(set) var stampKinds: [StampKind] = []
    /// The packages the bundle's isRefundStamp names, so a check-in can refresh a refunded package's pill.
    @ObservationIgnored private var refundGks: Set<String> = []
    /// Per package gk, the copies in now (the bundle's totalsOf got, each line clamped to its qty): the Clear ask's N.
    public private(set) var gots: [String: Int] = [:]
    /// The package the held Mark all Undo is for. nil when there is none: the next write on this device, a newer Mark all
    /// that adds a copy, a Clear or endBulkUndo() ends it (undo-removes-only-its-delta). A Worker apply does not.
    public private(set) var bulkUndoGk: String?
    private var bulkUndoTakes: [BulkTake] = []
    /// The log entry of the held Mark all, which its take-back's `undo` entry names.
    private var bulkUndoEntry: String?
    /// Counts the endings of the held Undo. A press captures it after its own ending, and its Undo count, awaited after,
    /// lands only if no later write ended the Undo meanwhile: else the late set would re-offer the Undo over that write.
    @ObservationIgnored private var undoEpoch = 0
    /// The check-in times the held Mark all found and left, so its Undo gives each line its own back.
    private var bulkUndoChecked = CheckedInHeld.none
    /// BulkRules.takenBack for the held takes against `received`, set wherever `received` changes while an Undo is held.
    private var bulkUndoHeld = 0
    /// The check-ins the held Undo would take back now: the one source of the Undo hint's count. 0 when none is held.
    public var bulkUndoCount: Int { bulkUndoGk == nil ? 0 : bulkUndoHeld }

    /// The Mark all Undo of a card that is no longer listed (Showing: Unreceived drops a package its Mark all completes). The
    /// shared Undo notice takes the card's place, `index` in `rows`, so the Undo keeps a control (undo-removes-only-its-delta).
    public struct VacatedUndo: Equatable, Sendable {
        public let gk, seller: String
        public let count, index: Int
        public var line: String { BulkNotice.line(count: count, seller: seller) }
    }
    /// The held Undo's notice. nil while its card is listed.
    public var vacatedUndo: VacatedUndo? {
        guard let gk = bulkUndoGk, let pkg = (liveRows + sourceRows).first(where: { $0.gk == gk }) else { return nil }
        return vacated(gk: gk, seller: pkg.seller, count: bulkUndoCount)
    }
    /// The notices whose Undo another write ended while the card was off the list. Each keeps its slot, drawn inert, so nothing
    /// below it moves under the pointer (no-layout-shift-under-pointer). endBulkUndo() drops them all, dismissVacated its own.
    /// They come in the cards' own order, not the order they ended in.
    public var lapsedUndos: [VacatedUndo] {
        lapsed.sorted { place(of: $0.gk) < place(of: $1.gk) }.compactMap { vacated(gk: $0.gk, seller: $0.seller, count: $0.count) }
    }
    private var lapsed: [(gk: String, seller: String, count: Int)] = []

    /// Where the sorted source holds a package, or past its end: the order of the notices that share one index.
    public func place(of gk: String) -> Int { sourceRows.firstIndex { $0.gk == gk } ?? sourceRows.count }

    private func vacated(gk: String, seller: String, count: Int) -> VacatedUndo? {
        guard !rows.contains(where: { $0.gk == gk }) else { return nil }
        let before = Set(sourceRows.prefix(place(of: gk)).map(\.gk))
        return VacatedUndo(gk: gk, seller: seller, count: count, index: rows.filter { before.contains($0.gk) }.count)
    }

    /// Ends the held Undo because another write has run. A held Undo whose card is off the list leaves its notice behind, inert.
    private func lapseBulkUndo() {
        if let v = vacatedUndo {
            lapsed.removeAll { $0.gk == v.gk }
            lapsed.append((v.gk, v.seller, v.count))
        }
        dropHeld()  // the takes and the held count go too, so a later Mark all never counts a lapsed Undo's stale takes
    }

    /// Drops the held Undo: its card, its takes, its check-in times and its held count. Every ending of the held Undo comes
    /// through here, so each one moves undoEpoch.
    private func dropHeld() {
        undoEpoch += 1
        bulkUndoGk = nil
        bulkUndoTakes = []
        bulkUndoEntry = nil
        bulkUndoChecked = .none
        bulkUndoHeld = 0
    }
    /// The store's postsSaved when checkInError was last set: only a Post after that is a good write that outdates the failure line.
    @ObservationIgnored private var errorPosts = 0

    public init(engine: RulesEngine, store: LedgerStore, options: ViewOptions = ViewOptions()) {
        self.engine = engine
        self.store = store
        self.options = options
    }

    /// Showing: true is Unreceived (src/app.jsx `hideDone`).
    public var hideReceived: Bool { options.hideDone }

    /// The empty list's sentence, as the web's (src/app.jsx). nil while a card shows, and on a ledger with no items.
    public var emptyLine: String? {
        guard rows.isEmpty, hasItems else { return nil }
        return hideReceived && query.isEmpty ? "Everything here has been checked in." : "No cards match that search."
    }

    private func json(_ value: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]), as: UTF8.self)
    }

    /// The saved Orders from and Sorted by, then the list (src/app.jsx, the load of `dateFilter` and `sortBy`).
    public func load() async throws {
        options.read(store)
        if let saved = (store.preference("sortBy") as? String).flatMap(PackageSort.init(rawValue:)) {
            sort = saved
        } else if sort != .newest {
            store.keepPreference("sortBy", sort.rawValue)
        }
        try await build()
    }

    /// The live items Orders from keeps, grouped, in Sorted by's order. With the stamped filter on, the list is the
    /// bundle's stampedPackagesOf on the kept, canceled-free items, refunded packages included
    /// (stamped-filter-on-the-pipeline). `liveRows` is every live package, whatever Orders from says, as Card in Hand reads
    /// it. Every value is built first, then rows and every map are set in one step after the last await, as
    /// MastheadModel.refresh does, so the view never draws a row without its maps. A failed call for one card's or
    /// line's entry leaves that entry empty and is thrown after. A failed call that builds the list, the filter
    /// included, throws before anything is set.
    private func build() async throws {
        let (filter, key) = (options.dateFilter, sort)
        // Orders from changed, here or on Tally: the reveals and the sticky lines end, and the order is worked out again.
        if let applied, applied != filter {
            revealed = []
            sticky = []
            order = nil
        }
        applied = filter
        let got = store.received()
        let held = store.stamps()
        // The recount runs only while an Undo is held. A failed call must not stop the list, so it counts 0.
        let heldGk = bulkUndoGk
        let takes = bulkUndoTakes
        var undoHeld = 0
        if heldGk != nil { undoHeld = (try? await BulkRules.takenBack(takes, received: got, engine: engine)) ?? 0 }
        let live = try await LiveItems.of(store.items(), stamps: held, engine: engine)
        let active = try await engine.call("dropCanceled", "[\(try json(store.items()))]")
        let range = try await ViewRange.range(filter, store: store, engine: engine)
        let keptLive = try await ViewRange.apply(live, range: range, engine: engine)
        let keptActive = try await ViewRange.apply(active, range: range, engine: engine)
        let facts = try await ViewRange.facts(filter, live: live, ranged: keptLive, store: store, engine: engine)
        let stampedGks = try await StampRules.keys(where: "hasStamp", in: held, engine: engine)
        let stampedRaw = try await engine.call("stampedPackagesOf", "[\(keptActive),\(try json(["$set": Array(stampedGks)]))]")
        let stamped = try JSONDecoder().decode([Package].self, from: Data(stampedRaw.utf8))
        let on = showStamped && !stamped.isEmpty
        let liveGrouped = try await engine.call("groupPackages", "[\(live)]")
        let newLive = try JSONDecoder().decode([Package].self, from: Data(liveGrouped.utf8))
        let grouped = on ? stampedRaw : try await engine.call("groupPackages", "[\(keptLive)]")
        // The order is worked out again only when the packages or the sort changed. A reload for a check-in, a stamp or a
        // sync reply keeps it, so no card moves under the pointer under a sort that reads the counts
        // (no-layout-shift-under-pointer; src/app.jsx `packageOrder`).
        let packages = try JSONDecoder().decode([Package].self, from: Data(grouped.utf8))
        let sorted: String
        if let order, order.sort == key, order.packages == packages {
            sorted = order.sorted
        } else {
            sorted = try await engine.call("sortPackages", "[\(grouped),\"\(key.rawValue)\",\(try json(got))]")
        }
        let newSource = try JSONDecoder().decode([Package].self, from: Data(sorted.utf8))
        let refunds = try await StampRules.keys(where: "isRefundStamp", in: held, engine: engine)
        let kinds = try await StampRules.kinds(engine: engine)
        // The maps cover the live lines the filter hides too, and the refunded packages the stamped list adds.
        let liveGks = Set(newLive.map(\.gk))
        let covered = newLive + newSource.filter { !liveGks.contains($0.gk) }
        var (updates, failure) = try await refresh(covered.map { ($0, $0.items) }, received: got, withStatic: true)
        let (texts, textFailure) = await stampTexts(stamped, held: held, refunds: refunds, received: got)
        updates += texts
        failure = failure ?? textFailure
        if on != showStamped { sticky = [] }  // the last stamp left, so the filter turns itself off: a filter change
        // The filter comes last: a query typed during any await above, or during this one, decides the rows set below. No await
        // may come between the last check and the sets.
        var seen: Int
        var shown: Listing
        repeat {
            seen = filterEpoch
            shown = try await listing(sorted, stamps: held, refunds: refunds, received: got)
        } while seen != filterEpoch
        // Orders from or Sorted by was picked during an await above: this list is the old choice's, so read again.
        guard filter == options.dateFilter, key == sort else { return try await build() }
        filterEpoch += 1  // a refilter still in flight read the old list, so its result is dropped
        failure = failure ?? shown.failure
        options.show(facts)
        order = (packages, key, sorted)
        source = sorted
        sourceRows = newSource
        rows = shown.rows
        narrowed = shown.narrowed
        stampedKeys = stampedGks
        hasItems = !store.items().isEmpty
        liveRows = newLive
        received = got
        loadedReceived = got
        // A press or a clear that ran during the awaits above set its own count, so this one only fills the same Undo.
        if bulkUndoGk == heldGk && bulkUndoTakes == takes { bulkUndoHeld = undoHeld }
        stamps = held
        stampedCount = stamped.count
        showStamped = on
        stampKinds = kinds
        refundGks = refunds
        labels = [:]
        done = [:]
        pills = [:]
        bars = [:]
        readouts = [:]
        details = [:]
        orderLinks = [:]
        bands = [:]
        refundPills = [:]
        gots = [:]
        lost = [:]
        tracks = [:]
        apply(updates)
        seedOpen()
        reflag()
        // Only a Post after the failure clears the line here. A reload from sync or a reply, or a Post that came before
        // the failure, must not hide a failure the owner has not retried.
        if checkInError != nil, store.postsSaved > errorPosts { checkInError = nil }
        if let failure { throw failure }
    }

    /// A card's pill, bar and copies in. A card the filter cut down reads them over the lines it shows, as the web card
    /// does (src/app.jsx PackageCard takes the filtered package), so the Clear ask counts only what Clear takes.
    public struct CardFigures: Equatable, Sendable {
        public var pill, refundPill: String?
        public var bar: Double?
        public var got = 0
    }

    public func figures(_ gk: String) -> CardFigures {
        narrowed[gk] ?? CardFigures(pill: pills[gk], refundPill: refundPills[gk], bar: bars[gk], got: gots[gk] ?? 0)
    }

    /// What the filter leaves of a list: the cards, the figures of each card it cut down, and the first failed figure's error.
    private struct Listing {
        let rows: [Package]
        let narrowed: [String: CardFigures]
        let failure: Error?
    }

    /// The bundle's filterPackages over `source`, input order kept. The stamps cross as data, so Find reads a stamp's label
    /// and note.
    private func listing(_ source: String, stamps: [String: [String: Any]], refunds: Set<String>,
                         received: [String: Int]) async throws -> Listing {
        let opts: [String: Any] = [
            "query": query, "hideDone": hideReceived, "received": received, "stamps": stamps,
            "sticky": ["$set": Array(sticky)], "revealed": ["$set": Array(revealed)],
        ]
        let out = try await engine.call("filterPackages", "[\(source),\(try json(opts))]")
        let shown = try JSONDecoder().decode([Package].self, from: Data(out.utf8))
        let cut = shown.filter { $0.hiddenByFilters > 0 }
        if cut.isEmpty { return Listing(rows: shown, narrowed: [:], failure: nil) }
        let (totals, totalsFailure) = try await refresh(cut.map { ($0, []) }, received: received, withStatic: false)
        let (texts, textFailure) = await stampTexts(cut.filter { refunds.contains($0.gk) }, held: stamps, refunds: refunds, received: received)
        var figures = Dictionary(cut.map { ($0.gk, CardFigures()) }, uniquingKeysWith: { first, _ in first })
        for u in totals + texts {
            switch u {
            case .pill(let k, let v): figures[k]?.pill = v
            case .refundPill(let k, let v): figures[k]?.refundPill = v
            case .bar(let k, let v): figures[k]?.bar = v
            case .got(let k, let v): figures[k]?.got = v
            default: break
            }
        }
        return Listing(rows: shown, narrowed: figures, failure: totalsFailure ?? textFailure)
    }

    /// Reads the cards again for the query, Showing, the sticky lines and the reveals as they are now. A result that a later
    /// refilter or a load's landing has passed is dropped.
    private func refilter() async throws {
        filterEpoch += 1
        let mine = filterEpoch
        let shown = try await listing(source, stamps: stamps, refunds: refundGks, received: received)
        guard mine == filterEpoch else { return }
        rows = shown.rows
        narrowed = shown.narrowed
        seedOpen()
        reflag()
        if let failure = shown.failure { throw failure }
    }

    private func allIn(_ items: [LedgerItem], _ counts: [String: Int]) -> Bool {
        items.allSatisfy { LineState(got: counts[$0.key] ?? 0, qty: $0.qty) == .done }
    }

    /// A card that stays listed keeps its state. One that enters the list opens unless every line it shows is in, by the
    /// store's counts, which another tab's check-in reaches before `received` does.
    private func seedOpen() {
        let counts = store.received()
        opened = Dictionary(rows.map { ($0.gk, opened[$0.gk] ?? !allIn($0.items, counts)) }, uniquingKeysWith: { a, _ in a })
    }

    public func isOpen(_ gk: String) -> Bool { opened[gk] ?? true }

    public func toggleOpen(_ gk: String) { opened[gk] = !isOpen(gk) }

    /// The web passes `done || stamped` to lostMail, done being over the lines the card shows.
    private func reflag() {
        var flags: [String: LostFlag] = [:]
        for p in rows where lost[p.gk] != nil && !stampedKeys.contains(p.gk) && !allIn(p.items, received) {
            flags[p.gk] = lost[p.gk]
        }
        if flags != lostFlags { lostFlags = flags }
    }

    /// The date line as the web card writes it (src/app.jsx PackageCard): the warning, the date, the tracking glyph.
    /// U+FE0E keeps the warning sign from drawing as emoji.
    public func dateRuns(_ pkg: Package) -> [DateRun] {
        var runs: [DateRun] = []
        if let flag = lostFlags[pkg.gk] {
            let why = flag.tier == .deadline ? "refund window closing, contact seller" : "may be lost"
            runs.append(DateRun(text: "\u{26A0}\u{FE0E} \(flag.days)d \u{2014} \(why) \u{00B7} ", token: flag.tier.token, bold: true))
        }
        if !pkg.date.isEmpty { runs.append(DateRun(text: "\(pkg.date) \u{00B7} ")) }
        switch tracks[pkg.gk] {
        case "tracked": runs += [DateRun(text: "\u{25CF}", token: "green"), DateRun(text: " tracked")]
        case "untracked": runs += [DateRun(text: "\u{25CB}", token: "manilaInk"), DateRun(text: " untracked")]
        default: break
        }
        return runs
    }

    public func dateText(_ gk: String) -> String {
        rows.first { $0.gk == gk }.map { dateRuns($0).map(\.text).joined() } ?? ""
    }

    /// Sets Sorted by, saves it as `sortBy`, and orders the list with the counts as they are now. A failed save throws
    /// after the list is ordered: the choice stays, and the next save writes it.
    public func setSort(_ key: PackageSort) async throws {
        sort = key
        order = nil
        var unsaved: Error?
        do { try store.savePreference("sortBy", key.rawValue) } catch { unsaved = error }
        try await build()
        if let unsaved { throw unsaved }
    }

    /// Sets Orders from, which Tally shares, saves it as `dateFilter`, and cuts the list again. A change ends the reveals and
    /// the sticky lines, as on the web (src/app.jsx, the effects on dateFilter). A failed save throws after the list is cut.
    public func setDateFilter(_ filter: DateFilter) async throws {
        var unsaved: Error?
        do { try options.choose(filter, in: store) } catch { unsaved = error }
        try await build()
        if let unsaved { throw unsaved }
    }

    /// The Last stepper: the bundle's bumpDays over Orders from.
    public func bumpDays(by step: Int) async throws {
        try await setDateFilter(try await ViewRange.bumped(options.dateFilter, by: step, engine: engine))
    }

    /// A new query is a new question: the reveals and the sticky lines end (src/app.jsx, the effects on query), and the
    /// cards are read again.
    public func setQuery(_ text: String) async throws {
        if text != query {
            revealed = []
            sticky = []
        }
        query = text
        try await refilter()
    }

    /// Showing. A change ends the sticky lines.
    public func setHideReceived(_ on: Bool) async throws {
        if on != hideReceived { sticky = [] }
        options.hideDone = on
        try await refilter()
    }

    /// The tab came on screen: the cards are seeded again, as the web's cards are made again on a view change, and the
    /// sticky lines end.
    public func viewOpened() async throws {
        opened = [:]
        seedOpen()  // before any await, so no card draws open and then closes
        try await showingChanged()
    }

    /// Showing changed on another tab, or the app came back: the sticky lines end and every card keeps its state. Orders
    /// from chosen on Tally since the last read cuts the list again.
    public func showingChanged() async throws {
        sticky = []
        if let applied, applied != options.dateFilter { try await build() } else { try await refilter() }
    }

    /// Shows the whole order of a card the filter cut down, or goes back to the matches. A failed read lands in checkInError.
    public func toggleReveal(_ gk: String) async {
        if revealed.remove(gk) == nil { revealed.insert(gk) }
        do { try await refilter() } catch { fail("Could not read the list. \(error.localizedDescription)") }
    }

    /// After a write of counts, the list is read again: under Showing a package now in drops, and a card the filter cut
    /// down reads its figures again. A failure lands in checkInError and is thrown.
    private func relist() async throws {
        do { try await refilter() } catch {
            fail("Saved, but the list could not refresh. \(error.localizedDescription)")
            throw error
        }
    }

    /// The band text of each stamped package and the refunded pill of each refunded one, both from the bundle.
    private func stampTexts(_ packages: [Package], held: [String: [String: Any]], refunds: Set<String>,
                            received: [String: Int]) async -> ([Update], Error?) {
        var calls: [(name: String, args: String)] = []
        var plan: [Update] = []
        do {
            for p in packages {
                calls.append(("stampBandText", "[\(try json(held[p.gk] ?? [:]))]"))
                plan.append(.band(p.gk, nil))
                if refunds.contains(p.gk) {
                    calls.append(("refundedPill", try refundArgs(p, received)))
                    plan.append(.refundPill(p.gk, nil))
                }
            }
        } catch { return ([], error) }
        var updates: [Update] = []
        var failure: Error?
        for (u, result) in zip(plan, await engine.calls(calls)) {
            do {
                let out = try JSONSerialization.jsonObject(with: Data(try result.get().utf8), options: [.fragmentsAllowed]) as? String
                switch u {
                case .band(let gk, _): updates.append(.band(gk, out))
                case .refundPill(let gk, _): updates.append(.refundPill(gk, out))
                default: break
                }
            } catch { failure = failure ?? error }
        }
        return (updates, failure)
    }

    /// refundedPill's arguments: the package's lines and only its own counts, as packagePill gets them.
    private func refundArgs(_ p: Package, _ received: [String: Int]) throws -> String {
        let own = Dictionary(p.items.compactMap { i in received[i.key].map { (i.key, $0) } }, uniquingKeysWith: { a, _ in a })
        return "[\(try encode(p.items)),\(try json(own))]"
    }

    private func encode<T: Encodable>(_ value: T) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }

    /// One map entry from the engine. A nil value removes the entry.
    private enum Update {
        case done(String, Bool), label(String, String?), readout(String, String?), detail(String, String?),
             link(String, URL?), pill(String, String?), bar(String, Double?), got(String, Int), band(String, String?), refundPill(String, String?),
             lost(String, LostFlag?), track(String, String?)
    }

    /// Synchronous, so the view sees all of the updates or none of them.
    private func apply(_ updates: [Update]) {
        for u in updates {
            switch u {
            case .done(let k, let v): done[k] = v
            case .label(let k, let v): labels[k] = v
            case .readout(let k, let v): readouts[k] = v
            case .detail(let k, let v): details[k] = v
            case .link(let k, let v): orderLinks[k] = v
            case .pill(let k, let v): pills[k] = v
            case .bar(let k, let v): bars[k] = v
            case .got(let k, let v): gots[k] = v
            case .band(let k, let v): bands[k] = v
            case .refundPill(let k, let v): refundPills[k] = v
            case .lost(let k, let v): lost[k] = v
            case .track(let k, let v): tracks[k] = v
            }
        }
    }

    /// One engine hop for the given packages: each listed line's isDone, countLabel and gotQty, and each package's
    /// pill and bar. `withStatic` adds what a check-in cannot change, the detail lines and the order link.
    /// It changes no state: it returns the updates and the first failed call's error. One failure must not stop the rest.
    private func refresh(_ targets: [(p: Package, items: [LedgerItem])], received: [String: Int],
                         withStatic: Bool) async throws -> ([Update], Error?) {
        enum Call { case done(String), label(String), readout(String), detail(String), link(String), pill(String), totals(String), lost(String), track(String) }
        var calls: [(name: String, args: String)] = []
        var plan: [Call] = []
        for (p, items) in targets {
            for it in items {
                let args = "[\(received[it.key] ?? 0),\(it.qty)]"
                calls += [("isDone", args), ("countLabel", args), ("gotQty", args)]
                plan += [.done(it.key), .label(it.key), .readout(it.key)]
                if withStatic {
                    calls.append(("itemDetail", "[\(try encode(it))]"))
                    plan.append(.detail(it.key))
                }
            }
            if withStatic {
                calls.append(("tcgplayerOrderUrl", "[\(try json(p.orderId))]"))
                plan.append(.link(p.gk))
                // done is false here: `reflag` hides the flag of a done or stamped card, which changes with no reload.
                calls.append(("lostMail", "[\(try json(p.date)),\(try json(p.tracking)),false,\(Int64(store.now()))]"))
                plan.append(.lost(p.gk))
                calls.append(("trackState", "[\(try json(p.tracking))]"))
                plan.append(.track(p.gk))
            }
            // Only this package's counts cross into JavaScript.
            let own = Dictionary(p.items.compactMap { i in received[i.key].map { (i.key, $0) } }, uniquingKeysWith: { a, _ in a })
            let packageArgs = "[\(try encode(p.items)),\(try json(own))]"
            calls += [("packagePill", packageArgs), ("totalsOf", packageArgs)]
            plan += [.pill(p.gk), .totals(p.gk)]
        }

        func string(_ out: String) throws -> String? {
            try JSONSerialization.jsonObject(with: Data(out.utf8), options: [.fragmentsAllowed]) as? String
        }
        var updates: [Update] = []
        var failure: Error?
        for (call, result) in zip(plan, await engine.calls(calls)) {
            do {
                let out = try result.get()
                switch call {
                case .done(let key): updates.append(.done(key, out == "true"))
                case .label(let key): updates.append(.label(key, try string(out)))
                case .readout(let key): updates.append(.readout(key, try string(out)))
                case .detail(let key): updates.append(.detail(key, try string(out)))
                case .link(let gk): updates.append(.link(gk, try string(out).flatMap { URL(string: $0) }))
                case .pill(let gk): updates.append(.pill(gk, try string(out)))
                case .track(let gk): updates.append(.track(gk, try string(out)))
                case .lost(let gk):
                    let f = try JSONSerialization.jsonObject(with: Data(out.utf8), options: [.fragmentsAllowed]) as? [String: Any]
                    let tier = (f?["tier"] as? String).flatMap(LostFlag.Tier.init(rawValue:))
                    updates.append(.lost(gk, tier.flatMap { t in (f?["days"] as? Int).map { LostFlag(tier: t, days: $0) } }))
                case .totals(let gk):
                    let t = try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any]
                    updates.append(.got(gk, t?["got"] as? Int ?? 0))
                    if let got = t?["got"] as? Int, let total = t?["total"] as? Int, got > 0, got < total {
                        updates.append(.bar(gk, Double(got) / Double(total)))
                    } else {
                        updates.append(.bar(gk, nil))
                    }
                }
            } catch { failure = failure ?? error }
        }
        return (updates, failure)
    }

    /// The package that holds the line, whole: a live one, or a refunded one the stamped list shows.
    private func package(holding key: String) -> Package? {
        (liveRows + sourceRows).first { $0.items.contains { $0.key == key } }
    }

    /// A tap: the bundle's toggleCount picks the count to write. Every failure, rule or save,
    /// lands in checkInError and is thrown.
    public func toggle(key: String) async throws {
        guard let item = package(holding: key)?.items.first(where: { $0.key == key }) else { return }
        do {
            let out = try await engine.call("toggleCount", "[\(store.received()[key] ?? 0),\(item.qty)]")
            guard let count = Int(out) else { throw RulesEngine.Failure.threw("toggleCount gave \(out)") }
            try await checkIn(key: key, count: count)
        } catch {
            if checkInError == nil { fail("Could not check in. \(error.localizedDescription)") }
            throw error
        }
    }

    /// For the view: a tap whose failure is already in checkInError.
    public func tap(key: String) async { try? await toggle(key: key) }

    /// The Packages tab came back: another view may have changed the counts. It reads the ledger again until `received`
    /// matches the store, as a write can land during a read. It compares against the last load, not `received`, which a
    /// check-in moves without redrawing the other lines. A failed read lands in checkInError and is thrown.
    public func catchUp() async throws {
        while store.received() != loadedReceived {
            do { try await load() } catch {
                fail("Could not read the list. \(error.localizedDescription)")
                throw error
            }
        }
    }

    /// A stepper tap, as the web stepper: one copy more or fewer, kept within 0 and the line's qty.
    /// It takes the checkbox's save path, checkIn, so a failure lands in checkInError.
    public func step(key: String, by delta: Int) async {
        guard let item = package(holding: key)?.items.first(where: { $0.key == key }) else { return }
        let got = min(store.received()[key] ?? 0, item.qty)  // an over-count steps from the clamped figure, as on the web
        try? await checkIn(key: key, count: min(max(got + delta, 0), item.qty))
    }

    public func checkIn(key: String, count: Int) async throws {
        let before = store.received()[key] ?? 0
        do { try store.commitReceived(key, count: count) } catch {
            fail("Could not save the check-in. \(error.localizedDescription)")
            throw error
        }
        checkInError = nil
        lapseBulkUndo()
        received = store.received()
        if count > 0 { sticky.insert(key) }  // as the web's setCount: the line stays listed until the filters change
        if count > before { requestRefocus() }
        if let pkg = package(holding: key), let item = pkg.items.first(where: { $0.key == key }) {
            try await reread(pkg, items: [item])
        }
        try await relist()
    }

    /// The package's labels, pill and bar (and a refunded package's pill) from the counts now in `received`.
    private func reread(_ pkg: Package, items: [LedgerItem]) async throws {
        do {
            var (updates, failure) = try await refresh([(pkg, items)], received: received, withStatic: false)
            if refundGks.contains(pkg.gk) {
                let (texts, textFailure) = await stampTexts([pkg], held: stamps, refunds: [pkg.gk], received: received)
                updates += texts.filter { if case .refundPill = $0 { return true } else { return false } }
                failure = failure ?? textFailure
            }
            apply(updates)
            if let failure { throw failure }
        } catch {
            fail("Saved, but the label could not refresh. \(error.localizedDescription)")
            throw error
        }
    }

    /// Mark all received (on) or Clear check-ins (off) on one card: every line it shows goes to its qty or to 0, in one save
    /// at one time, as the web's onBulk(pkg.items) does. A Mark all keeps what it added for the Undo; a Clear ends the Undo
    /// and leaves none. A failure, rule or save, lands in checkInError and is thrown.
    public func bulk(gk: String, on: Bool) async throws {
        guard let pkg = rows.first(where: { $0.gk == gk }) else { return }
        let takes: [BulkTake]
        let entry: String?
        let checkedBefore = store.checkedInAt()
        do {
            let before = store.received()
            let counts = try await BulkRules.counts(pkg.items, on: on, received: before, engine: engine)
            takes = on ? try await BulkRules.takes(pkg.items, received: before, engine: engine) : []
            entry = try store.commitBulk(pkg.items.compactMap { i -> (key: String, count: Int)? in counts[i.key].map { (key: i.key, count: $0) } }, gk: gk)
        } catch {
            fail("Could not save the check-in. \(error.localizedDescription)")
            throw error
        }
        checkInError = nil
        let stamped = store.checkedInAt()
        received = store.received()
        if !takes.isEmpty { requestRefocus() }  // takes are the copies a Mark all added; a Clear has none
        // A Mark all that adds nothing has nothing to undo, so the held Undo stays. A Clear, or a Mark all that adds, ends it.
        // A new Undo sets its gk only after its count is known, so the hint never shows a count from before the press.
        if !on || !takes.isEmpty {
            lapseBulkUndo()
            if on { lapsed.removeAll { $0.gk == gk } }  // the card is held again, so one notice per card
        }
        let epoch = undoEpoch
        let counted = takes.isEmpty ? bulkUndoTakes : takes
        if on && !counted.isEmpty {
            let n: Int
            do { n = try await BulkRules.takenBack(counted, received: received, engine: engine) } catch {
                fail("Saved, but the Undo count could not refresh. \(error.localizedDescription)")
                throw error
            }
            if undoEpoch == epoch && (!takes.isEmpty || bulkUndoGk != nil) {
                bulkUndoTakes = counted
                bulkUndoHeld = n
                if !takes.isEmpty {
                    bulkUndoGk = gk
                    bulkUndoEntry = entry
                    bulkUndoChecked = CheckedInHeld(before: checkedBefore, stamped: stamped)
                }
            }
        }
        // The lines are the card's. The figures in the maps are the whole package's.
        try await reread(sourceRows.first { $0.gk == gk } ?? pkg, items: pkg.items)
        try await relist()
    }

    /// Takes back the last Mark all's own delta and keeps every later edit. With nothing held it writes nothing.
    public func undoBulk() async throws {
        guard let gk = bulkUndoGk else { return }
        let takes = bulkUndoTakes
        let checked = bulkUndoChecked
        let entry = bulkUndoEntry
        dropHeld()  // not endBulkUndo(): the lapsed notices keep their slots (no-layout-shift-under-pointer)
        do {
            let counts = try await BulkRules.undone(takes, received: store.received(), engine: engine)
            try store.commitReceived(counts, checkIn: false, checkedInBack: checked, undoing: entry)
        } catch {
            fail("Could not take back the check-ins. \(error.localizedDescription)")
            throw error
        }
        checkInError = nil
        received = store.received()
        // Whole: the query may have changed since the Mark all, and a line it hides now was taken back too.
        if let pkg = sourceRows.first(where: { $0.gk == gk }) { try await reread(pkg, items: pkg.items) }
        try await relist()
    }

    /// A tab change, a restore or a Reset: the held Undo is gone, and so are the notices left by earlier ones.
    public func endBulkUndo() {
        dropHeld()
        lapsed = []
    }

    /// Dismisses one vacated notice. It ends the held Undo only when the notice is the held one's, and every other notice
    /// keeps its slot (no-layout-shift-under-pointer).
    public func dismissVacated(gk: String) {
        if bulkUndoGk == gk { dropHeld() }
        lapsed.removeAll { $0.gk == gk }
    }

    /// The kind a Save would store for the picked chip and the note (the bundle's stampKindFor): "" when there is nothing
    /// to save. The editor asks it for Save's state and again at save time.
    public func stampKind(kind: String, note: String) async throws -> String {
        try await StampRules.kindFor(kind: kind, note: note, engine: engine)
    }

    /// Stamps the package (the one stamp writer, StampWriter), then reads the ledger again: a refund leaves the list,
    /// and the stamped count and the bands follow. A failure lands in checkInError and is thrown.
    public func stamp(_ gk: String, kind: String, note: String) async throws {
        try await write("Could not save the stamp.") { try await StampWriter.write(gk, kind: kind, note: note, store: store, engine: engine) }
    }

    /// Removes the package's stamp: a tombstone (stamp-removal-writes-a-tombstone), then the same reload.
    public func removeStamp(_ gk: String) async throws {
        try await write("Could not remove the stamp.") { try await StampWriter.remove(gk, store: store, engine: engine) }
    }

    /// Turns the stamped filter on or off and reads the list again. It changes the list, not the counts.
    /// A failed read lands in checkInError and is thrown.
    public func toggleStamped() async throws {
        showStamped.toggle()
        sticky = []
        do { try await load() } catch {
            showStamped.toggle()  // the rows on screen are still the old filter's, so the cell says that filter
            fail("Could not read the list. \(error.localizedDescription)")
            throw error
        }
        checkInError = nil
    }

    /// Called after a saved press that added copies.
    private func requestRefocus() {
        guard options.refocusAfterCheckIn, findHoldsKeys, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        refocusRequest += 1
    }

    private func fail(_ message: String) {
        errorPosts = store.postsSaved
        checkInError = message
    }

    private func write(_ failure: String, _ act: () async throws -> Void) async throws {
        do { try await act() } catch {
            fail("\(failure) \(error.localizedDescription)")
            throw error
        }
        lapseBulkUndo()
        do { try await load() } catch {
            fail("Saved, but the list could not refresh. \(error.localizedDescription)")
            throw error
        }
        checkInError = nil
    }
}
