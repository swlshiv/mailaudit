import Foundation

/// Where the Worker stands, as the Sync panel's Server line and the Sync row read it.
public enum SyncServerState: Equatable, Sendable {
    case noKey, notChecked, refused, badShape, tooBig, unreachable, connected

    /// The web's serverStatus wording.
    public var text: String {
        switch self {
        case .noKey: "No sync key on this device"
        case .notChecked: "Not checked"
        case .refused: "Sync key refused"
        case .badShape: "Ledger shape refused"
        case .tooBig: "Ledger too big for the server"
        case .unreachable: "Could not be reached"
        case .connected: "Connected"
        }
    }
}

/// The text of the Ledger tab's Sync row and panel (src/app.jsx syncSays, the Sync LedgerRow, lastSyncText).
public enum SyncPanel {
    /// What the Sync row says: its sub line and its value, and whether the sync needs a fix (the value is then manilaInk).
    /// `code` is SyncLine.code's answer. The stale and unreadable-photos states reach the row only through it;
    /// with none, the server state names the cause. The sub line is the line's words without their " \u{2014} tap" tail.
    /// A missing key does not count as a fix while the panel is open, so "Set up" turns accent then.
    public static func row(_ state: SyncServerState, open: Bool, lastSyncAt: Double?, code: String? = nil) -> (sub: String, value: String, needsFix: Bool) {
        let cause = code ?? cause(of: state, open: open)
        let value = state == .noKey || cause == "sync-key" ? "Set up" : cause == nil ? "On" : "Check"
        guard let line = SyncLine.text(for: cause, lastSyncAt: lastSyncAt) else {
            return healthy(open: open, lastSyncAt, value: value)
        }
        return (line.components(separatedBy: " \u{2014} tap")[0], value, true)
    }

    private static func cause(of state: SyncServerState, open: Bool) -> String? {
        switch state {
        case .noKey: open ? nil : "sync-key"
        case .refused: "no-access"
        case .tooBig: "too-big"
        case .badShape: "bad-shape"
        case .unreachable: "unknown"
        case .connected, .notChecked: nil
        }
    }

    private static func healthy(open: Bool, _ at: Double?, value: String) -> (sub: String, value: String, needsFix: Bool) {
        let says = at.map { "Backed up \(isoDay($0))" } ?? "Not synced yet"
        return (says + (open ? " \u{2014} tap to close" : ""), value, false)
    }

    static func isoDay(_ at: Double) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        return f.string(from: Date(timeIntervalSince1970: at / 1000))
    }

    /// "Not yet" for nil, else short month, day, hour and minute: "Aug 12, 2:03 PM". The pattern is explicit,
    /// because the system date styles write "Aug 12 at 2:03 PM" on this OS and the web writes the comma.
    /// ponytail: the pattern is the English one, so another locale gets English field order. Add a template per locale if one ships.
    public static func lastSyncText(_ at: Double?, locale: Locale, timeZone: TimeZone) -> String {
        guard let at else { return "Not yet" }
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = timeZone
        f.dateFormat = "MMM d, h:mm a"
        return f.string(from: Date(timeIntervalSince1970: at / 1000))
    }
}
