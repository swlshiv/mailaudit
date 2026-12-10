import Foundation
import Observation

/// What a post would check in: the envelope and the copies, as the bundle's handStep planned them.
public struct HandOffer: Equatable, Sendable {
    public let gk: String
    public let plan: [PlanStep]
    /// How many of the plan's copies are the held card's. A post that carries none needs no button: the line's own tap checks the typed card in.
    public let heldCopies: Int
}

/// A normalized card name and the copies held of it (owner item 76 a: the held line is a list). The shape is a
/// matchEnvelope entry. The box and chip words live here so a test can pin them.
public struct HeldName: Codable, Equatable, Sendable {
    public let name: String
    public let qty: Int

    public init(name: String, qty: Int) {
        self.name = name
        self.qty = qty
    }

    public static func boxLine(_ held: [HeldName]) -> String { "" }
    public static func chipText(_ held: [HeldName]) -> String { "" }
}

/// One envelope of today's pile: copies in over copies ordered, over the whole envelope and not today's alone.
public struct HandDayRow: Equatable, Sendable {
    public let gk, seller: String
    public let got, qty: Int
    public var short: Bool { got < qty }
}

/// A short envelope of today's pile: the cards still owed, and how many copies are owed. `owedLines` is the one home of each
/// owed card with its copies still owed, "1 Lightning Bolt", sorted by card name, as `groupPackages` returns them; `missing` is the names alone.
public struct HandShortRow: Equatable, Sendable {
    public let gk, seller: String
    public let missing: [String]
    public let owedLines: [String]
    public let left: Int
}

/// The right page of the end of mail day. `allWell` is true when no envelope is short and none is past 14 days.
public struct HandNotNormal: Equatable, Sendable {
    public let rows: [HandShortRow]
    public let allWell: Bool
    /// What the page says when `allWell` (ux-all-is-well). One home, so a test can pin it.
    public static let allWellText = "All is well."
}

/// Card in Hand session state (duo-card-in-hand). The rules are handHits and handStep in the bundle
/// (rules-run-in-javascriptcore). Typing and closing write nothing. Only post() saves, as one save.
/// It ranks and never picks: a card checks in only when it names one open envelope
/// (orphaned-mail-never-decides). It holds no key (the-token-is-a-credential).
@MainActor @Observable
public final class HandModel {
    @ObservationIgnored private let engine: RulesEngine
    @ObservationIgnored private let store: LedgerStore
    /// normName of a held card. After a post it is whatever the rules reply still holds; New envelope makes it a stray.
    private var heldName: String?
    public var held: [HeldName] { heldName.map { [HeldName(name: $0, qty: 1)] } ?? [] }
    /// Names newEnvelope released. They are shown, never checked in, and decide nothing.
    public private(set) var strays: [String] = []
    public private(set) var hits: [String] = []
    public private(set) var offer: HandOffer?
    /// Set when a post cannot save; the call throws too. Cleared by the next save that works.
    public private(set) var error: String?
    /// The store generation the offer was planned at. A write since makes the plan stale.
    @ObservationIgnored private var offeredAt = -1
    /// The held name the rules want once the offer posts: the old one, or none when the post named it.
    @ObservationIgnored private var heldAfterPost: String?

    /// Typed-name reads in call order: each waits for the one before it.
    @ObservationIgnored private var queue: Task<Void, Never> = Task {}
    /// normName of each copy the offer checks in. A post removes them from the strays.
    @ObservationIgnored private var offerNames: Set<String> = []
    /// Bumped when the envelope ends or the sheet closes, so a read begun before it drops its reply.
    @ObservationIgnored private var ended = 0

    private struct Step: Decodable { let action: String; let gk: String?; let plan: [PlanStep]?; let held: String? }

    public init(engine: RulesEngine, store: LedgerStore) {
        self.engine = engine
        self.store = store
    }

    /// Reads the held name and the typed text against the open packages. Writes nothing. Calls queue in call order,
    /// so a later card reads the held name an earlier one left. A write that lands while a call reads outdates
    /// its reply, so the same text is read again in the same slot: a post never has a held name brought back. A
    /// New envelope or a close that lands first drops the reply, so a card typed before it never reaches the next envelope.
    public func type(_ name: String, replacing: String? = nil) async throws {
        let endedAtType = ended
        let before = queue
        let run = Task { await before.value; try await self.read(name, endedAtType) }
        queue = Task { _ = await run.result }
        try await run.value
    }

    private func read(_ name: String, _ endedAtType: Int) async throws {
        while true {
            let (gen, heldAtStart) = (store.generation, heldName)
            // LiveItems already drops refunded packages, so the rules get an empty refunded set.
            let items = try await LiveItems.of(store.items(), stamps: store.stamps(), engine: engine)
            let got = try LiveItems.json(store.received())
            let none = "{\"$set\":[]}"
            let typed = try LiveItems.json(name)
            let found = try await engine.call("handHits", "[\(items),\(typed),\(got),\(none)]")
            let out = try await engine.call("handStep", "[\(items),\(got),\(none),\(try LiveItems.json(heldName ?? NSNull())),\(typed)]")
            let step = try JSONDecoder().decode(Step.self, from: Data(out.utf8))
            let hitList = try JSONDecoder().decode([String].self, from: Data(found.utf8))
            var names = Set<String>()
            if step.action == "post", let plan = step.plan {
                for s in plan {
                    guard let n = store.items().first(where: { ($0["key"] as? String) == s.itemKey })?["name"] as? String else { continue }
                    names.insert(try JSONDecoder().decode(String.self, from: Data(try await engine.call("normName", "[\(try LiveItems.json(n))]").utf8)))
                }
            }
            guard ended == endedAtType else { hits = []; return }
            guard store.generation == gen else { continue }
            hits = hitList
            if step.action == "post", let gk = step.gk, let plan = step.plan {
                // The held card came along when the post names it (step.held moved off it): the plan's copies beyond the typed one.
                let carried = heldAtStart != nil && step.held != heldAtStart ? max(0, plan.reduce(0) { $0 + $1.take } - 1) : 0
                offer = HandOffer(gk: gk, plan: plan, heldCopies: carried)
                offeredAt = gen
                heldAfterPost = step.held
                offerNames = names
            } else {
                offer = nil
                heldName = step.held
            }
            return
        }
    }

    /// Checks in the offered copies in one save, then lets go of the offer. The held name stays only if the post did not name it.
    public func post() async throws {
        guard let o = offer else { return }
        guard store.generation == offeredAt else {
            offer = nil
            error = OrphanedNotice.refusal(.changed)
            throw OrphanedFailure.changed
        }
        let got = store.received()
        try store.commit(noting: &error) {
            for s in o.plan { store.setReceived(s.itemKey, count: (got[s.itemKey] ?? 0) + s.take) }
        }
        store.postsSaved += 1
        offer = nil
        heldName = heldAfterPost
        hits = []
        strays.removeAll { offerNames.contains($0) }
    }

    public func endCard() {}

    /// The envelope the held card waited on has ended. Nothing is saved. The matches go too: they were read for the
    /// ended envelope's card, so a tie left behind would contradict "It no longer decides an envelope".
    public func newEnvelope() {
        if let h = heldName, !strays.contains(h) { strays.append(h) }
        heldName = nil
        offer = nil
        hits = []
        ended += 1
    }

    /// The sheet closes. Held cards stay held, so the next card still decides them.
    public func close() {
        offer = nil
        hits = []
        ended += 1
    }

    // MARK: end of mail day (duo-card-in-hand, owner ruling item 79 a)

    /// The envelopes with a copy checked in since local midnight of `now`: a line whose count is above 0 and whose stamp
    /// is at or after midnight (an un-check stamps a line with no count, so it is no check-in). Each row totals the whole
    /// envelope. An envelope with no check-in today is not in the pile, a held card included. Writes nothing.
    public func todaysPile(now: Date, calendar: Calendar) async throws -> [HandDayRow] {
        try await todaysEnvelopes(now: now, calendar: calendar).map { e in
            HandDayRow(gk: e.pkg.gk, seller: e.pkg.seller, got: e.got, qty: e.qty)
        }
    }

    /// The short envelopes of today's pile, each with the cards it still owes. `pastCount` is the envelopes past 14 days
    /// (PastTransitModel), which the page also counts before it says all is well. nil means that list could not be read, so
    /// the days past are unknown and the page never says all is well (ux-unknown-is-not-empty).
    public func notNormalToday(now: Date, calendar: Calendar, pastCount: Int?) async throws -> HandNotNormal {
        let rows = try await todaysEnvelopes(now: now, calendar: calendar).compactMap { e -> HandShortRow? in
            guard e.got < e.qty else { return nil }
            let owed = e.pkg.items.filter { (e.received[$0.key] ?? 0) < $0.qty }
            return HandShortRow(gk: e.pkg.gk, seller: e.pkg.seller, missing: owed.map(\.name),
                                owedLines: owed.map { "\($0.qty - (e.received[$0.key] ?? 0)) \($0.name)" }, left: e.qty - e.got)
        }
        return HandNotNormal(rows: rows, allWell: rows.isEmpty && pastCount == 0)
    }

    private struct DayEnvelope { let pkg: Package; let got, qty: Int; let received: [String: Int] }

    /// The live packages (LiveItems.of: canceled and refunded are out) with a check-in since local midnight, in the
    /// bundle's groupPackages order. The group keys come from the bundle, not a copy of gkOf.
    private func todaysEnvelopes(now: Date, calendar: Calendar) async throws -> [DayEnvelope] {
        let midnight = calendar.startOfDay(for: now).timeIntervalSince1970 * 1000
        let (received, stamped) = (store.received(), store.checkedInAt())
        let live = try await LiveItems.of(store.items(), stamps: store.stamps(), engine: engine)
        let out = try await engine.call("groupPackages", "[\(live)]")
        let packages = try JSONDecoder().decode([Package].self, from: Data(out.utf8))
        return packages.compactMap { pkg in
            guard pkg.items.contains(where: { (received[$0.key] ?? 0) > 0 && (stamped[$0.key] ?? 0) >= midnight }) else { return nil }
            let got = pkg.items.reduce(0) { $0 + min($1.qty, received[$1.key] ?? 0) }
            return DayEnvelope(pkg: pkg, got: got, qty: pkg.items.reduce(0) { $0 + $1.qty }, received: received)
        }
    }
}
