import Foundation
import Observation

/// The two list tabs that have the Filters popover.
public enum ListTab: Sendable { case packages, tally }

/// The Packages sort keys. The raw value is the key sortPackages takes. The labels are PKG_SORTS in the rules bundle
/// (ViewOptions.packageSorts), not a copy here.
public enum PackageSort: String, CaseIterable, Sendable {
    case newest, oldest, value, rate, seller
}

/// The Orders from presets (src/app.jsx `dateFilter.preset`). The labels are RANGES in the rules bundle
/// (ViewOptions.rangePresets).
public enum RangePreset: CaseIterable, Sendable {
    case all, d30, d45, d60, d90, days, custom

    /// The value the saved `dateFilter.preset` holds: a string, or the number of days.
    var saved: Any {
        switch self {
        case .all: "all"
        case .d30: 30
        case .d45: 45
        case .d60: 60
        case .d90: 90
        case .days: "days"
        case .custom: "custom"
        }
    }

    init?(saved value: Any?) {
        guard let match = Self.allCases.first(where: { preset in
            if let n = value as? Int { return preset.saved as? Int == n }
            if let s = value as? String { return preset.saved as? String == s }
            return false
        }) else { return nil }
        self = match
    }
}

/// One cell of the By month picker, from the bundle's monthChoices: the order months that exist, newest first. `from` and
/// `to` are the ISO days the cell picks.
public struct MonthChoice: Decodable, Equatable, Sendable {
    public let key, label, from, to: String
}

/// Orders from, the filter the bundle's dateRange reads: `from` and `to` are ISO days, `days` the text of the Last field.
/// It is saved in ledger.json under `dateFilter`, as the web's snapshot writes it (saved-state-shape).
public struct DateFilter: Equatable, Sendable {
    public var preset = RangePreset.all
    public var from = ""
    public var to = ""
    public var days: String?

    public init() {}

    /// A saved value; nil for a value that is no filter.
    init?(saved value: Any?) {
        guard let d = value as? [String: Any], let preset = RangePreset(saved: d["preset"]) else { return nil }
        self.preset = preset
        from = d["from"] as? String ?? ""
        to = d["to"] as? String ?? ""
        days = d["days"] as? String
    }

    /// The object the store keeps and the bundle's dateRange reads.
    var saved: [String: Any] {
        var out: [String: Any] = ["preset": preset.saved, "from": from, "to": to]
        if let days { out["days"] = days }
        return out
    }

    /// This filter with a whole month picked.
    public func picking(_ month: MonthChoice) -> DateFilter {
        var next = self
        next.preset = .custom
        next.from = month.from
        next.to = month.to
        return next
    }
}

/// A canceled order, as the bundle's canceledPackagesOf returns it (canceled-orders-leave-the-list).
public struct CanceledPackage: Decodable, Equatable, Sendable {
    public let gk, orderId, seller, date: String
    public let items: [LedgerItem]
}

/// What the Filters popover and the Canceled page read, worked out by whichever list loads.
struct ViewFacts {
    var lineCount = 0
    var outsideCount = 0
    var canceledCount = 0
    var canceled: [CanceledPackage] = []
    var months: [MonthChoice] = []
    var monthKey: String?
    var rangePresets: [(preset: RangePreset, label: String)] = []
    var packageSorts: [(sort: PackageSort, label: String)] = []
}

/// The view choices the lists share. Showing is one choice for Packages and Tally (src/app.jsx `hideDone`), and is never
/// saved (saved-state-shape, ruled-head-showing-unreceived). Orders from is one choice too, saved in ledger.json
/// (date-filter-spans-ledger-views). "Keep typing" is a setting of this device, in UserDefaults and never in ledger.json
/// (find-refocus-after-check-in).
@MainActor @Observable
public final class ViewOptions {
    /// The UserDefaults key of "Keep typing". The name is frozen (native-files-are-frozen).
    public static let refocusKey = "dev.shivinate.manifest.refocusAfterCheckIn"

    /// Showing: true is Unreceived. Every launch starts there.
    public var hideDone = true
    /// Orders from, one choice for Packages and Tally. The lists set it (setDateFilter on either model).
    public private(set) var dateFilter = DateFilter()
    /// The lines Orders from keeps, and the lines it leaves out: the sub line of the Orders from row.
    public private(set) var lineCount = 0
    public private(set) var outsideCount = 0
    /// The canceled lines the ledger holds and their orders, newest first, whatever Orders from says.
    public private(set) var canceledCount = 0
    public private(set) var canceled: [CanceledPackage] = []
    /// The months the By month picker offers, over every order, and the one a custom range reads as.
    public private(set) var months: [MonthChoice] = []
    public private(set) var monthKey: String?
    /// The Orders from presets and the Packages sort keys with their labels, in the bundle's order.
    public private(set) var rangePresets: [(preset: RangePreset, label: String)] = []
    public private(set) var packageSorts: [(sort: PackageSort, label: String)] = []
    /// "Keep typing": after a check-in under a Find query, the Find pill takes focus again. On when no value is saved.
    public var refocusAfterCheckIn: Bool {
        didSet { defaults.set(refocusAfterCheckIn, forKey: Self.refocusKey) }
    }
    @ObservationIgnored private let defaults: UserDefaults
    /// The store's clock when the app last left the foreground. nil while it is in front.
    @ObservationIgnored private var leftAt: Double?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        refocusAfterCheckIn = defaults.object(forKey: Self.refocusKey) as? Bool ?? true
    }

    /// How many filters are off their load default on `tab`: Orders from other than All time, and on Packages the Stamped
    /// filter. Showing and the sorts never count (src/app.jsx `filtersOn`).
    public func activeFilterCount(on tab: ListTab, stampedOn: Bool) -> Int {
        (dateFilter.preset != .all ? 1 : 0) + (tab == .packages && stampedOn ? 1 : 0)
    }

    /// Takes the saved Orders from, as the web does: only a value that is there replaces the one held (src/app.jsx
    /// `if (data.dateFilter)`). A ledger without one gets the held choice, so its next save keeps it.
    func read(_ store: LedgerStore) {
        if let saved = DateFilter(saved: store.preference("dateFilter")) {
            if saved != dateFilter { dateFilter = saved }
        } else if dateFilter != DateFilter() {
            store.keepPreference("dateFilter", dateFilter.saved)
        }
    }

    /// Keeps the choice and writes it. A failed write throws, and the choice stays: the next save writes it.
    func choose(_ filter: DateFilter, in store: LedgerStore) throws {
        dateFilter = filter
        try store.savePreference("dateFilter", filter.saved)
    }

    /// Sets what a list's load worked out. Synchronous, so the view sees all of it with the rows or none of it.
    func show(_ facts: ViewFacts) {
        lineCount = facts.lineCount
        outsideCount = facts.outsideCount
        canceledCount = facts.canceledCount
        canceled = facts.canceled
        months = facts.months
        monthKey = facts.monthKey
        rangePresets = facts.rangePresets
        packageSorts = facts.packageSorts
    }

    /// The app went to the background (src/app.jsx, the visibilitychange effect: hiddenAt).
    public func leftForeground(in store: LedgerStore) { leftAt = store.clock() }

    /// The app came back. After RESUME_RESET_MS away, read from the bundle against the store's clock, Showing starts over on
    /// Unreceived (ruled-head-resume-is-reopening). Returns whether Showing changed, so the caller reads the lists again: on
    /// the web a return that finds Showing already on Unreceived changes nothing, and its sticky rows stay. A return with no
    /// earlier leave does nothing.
    public func returnedToForeground(in store: LedgerStore, engine: RulesEngine) async throws -> Bool {
        guard let left = leftAt else { return false }
        leftAt = nil
        guard let ms = Double(try await engine.constant("RESUME_RESET_MS")), store.clock() - left >= ms, !hideDone else { return false }
        hideDone = true
        return true
    }
}

extension LedgerStore {
    /// The view preferences the web keeps in its snapshot. A merge never moves them: each device keeps its own
    /// (src/merge-rules.mjs mergeLedger).
    static let preferenceKeys = ["dateFilter", "sortBy", "itemSort"]

    func preference(_ key: String) -> Any? { doc[key] }

    /// Puts a preference in the ledger without writing the file; the next save writes it.
    func keepPreference(_ key: String, _ value: Any) { doc[key] = value }

    /// Writes one preference. A choice of view is not ledger data: it arms no sync POST and moves no generation, as the
    /// web's save of it arms no push (saved-state-shape).
    func savePreference(_ key: String, _ value: Any) throws {
        keepPreference(key, value)
        try save()
    }
}

/// The date range the Packages, Tally and Masthead models share: the bundle's dateRange against the store's clock, then
/// inRange.
@MainActor
enum ViewRange {
    /// `null`, or the `{from, to}` object dateRange gives, as JSON.
    static func range(_ filter: DateFilter, store: LedgerStore, engine: RulesEngine) async throws -> String {
        try await engine.call("dateRange", "[\(try LiveItems.json(filter.saved)),\(try LiveItems.json(store.clock()))]")
    }

    /// The items inRange keeps. With no range every item stays, and no call is made.
    static func apply(_ itemsJSON: String, range: String, engine: RulesEngine) async throws -> String {
        range == "null" ? itemsJSON : try await engine.call("inRange", "[\(itemsJSON),\(range)]")
    }

    /// The figures the popover and the Canceled page read. `live` is the ledger's live items and `ranged` the ones the
    /// filter keeps; the canceled orders and the months come from every item.
    static func facts(_ filter: DateFilter, live: String, ranged: String, store: LedgerStore,
                      engine: RulesEngine) async throws -> ViewFacts {
        func count(_ itemsJSON: String) throws -> Int {
            (try JSONSerialization.jsonObject(with: Data(itemsJSON.utf8)) as? [Any])?.count ?? 0
        }
        var facts = ViewFacts()
        let all = try LiveItems.json(store.items())
        facts.lineCount = try count(ranged)
        facts.outsideCount = try count(live) - facts.lineCount
        facts.canceledCount = try count(all) - count(try await engine.call("dropCanceled", "[\(all)]"))
        facts.canceled = try JSONDecoder().decode(
            [CanceledPackage].self, from: Data(try await engine.call("canceledPackagesOf", "[\(all)]").utf8))
        facts.months = try JSONDecoder().decode(
            [MonthChoice].self, from: Data(try await engine.call("monthChoices", "[\(all)]").utf8))
        let key = try await engine.call("monthKeyOf", "[\(try LiveItems.json(filter.saved))]")
        facts.monthKey = try JSONSerialization.jsonObject(with: Data(key.utf8), options: [.fragmentsAllowed]) as? String
        facts.rangePresets = try await table("RANGES", engine: engine).compactMap { row in
            RangePreset(saved: row.0).map { ($0, row.1) }
        }
        facts.packageSorts = try await table("PKG_SORTS", engine: engine).compactMap { row in
            (row.0 as? String).flatMap(PackageSort.init(rawValue:)).map { ($0, row.1) }
        }
        return facts
    }

    /// A bundle constant of `[key, label]` pairs.
    private static func table(_ name: String, engine: RulesEngine) async throws -> [(Any, String)] {
        let raw = try await engine.constant(name)
        let rows = (try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [[Any]]) ?? []
        return rows.compactMap { $0.count == 2 ? ($0[0], $0[1] as? String ?? "") : nil }
    }

    /// The Last stepper: the bundle's bumpDays over the filter.
    static func bumped(_ filter: DateFilter, by step: Int, engine: RulesEngine) async throws -> DateFilter {
        let out = try await engine.call("bumpDays", "[\(try LiveItems.json(filter.saved)),\(step)]")
        return DateFilter(saved: try JSONSerialization.jsonObject(with: Data(out.utf8))) ?? filter
    }
}
