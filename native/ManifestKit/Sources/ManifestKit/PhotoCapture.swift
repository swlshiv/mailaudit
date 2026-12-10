import Foundation

/// Shrinks a picture, stores the blob, then puts only its id on a live envelope.
@MainActor
public final class PhotoCapture {
    private let store: PhotoStore
    private let ledger: LedgerStore
    private static var seq = 0
    /// Ids a stage call is writing or has written, and has not handed back. No draft or envelope can name one
    /// yet, so the sweep keeps them. A caller puts the id on its draft or envelope with no await in between.
    private(set) static var inFlight: Set<String> = []
    /// Runs between the blob's write and stage's return, so a test can sweep right there. The app sets none.
    var afterWrite: (@MainActor () async -> Void)?

    public init(store: PhotoStore, ledger: LedgerStore) {
        self.store = store
        self.ledger = ledger
    }

    /// pho-<time>-<seq><random>: a name the Worker route accepts, as newPhotoId in src/app.jsx makes it.
    public static func newID() -> String {
        seq += 1
        let rand = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(8))
        return "pho-\(String(Int(Date().timeIntervalSince1970 * 1000), radix: 36))-\(String(seq, radix: 36))\(rand)"
    }

    /// The envelope is checked before the blob is written, so a refusal leaves no blob behind. A blob
    /// whose id cannot be saved stays for the orphan sweep (orphan-sweep-drops-unused-photos).
    public func add(_ data: Data, toEnvelope envelopeID: String) async throws -> String {
        guard ledger.hasLiveEnvelope(envelopeID) else { throw LedgerEditError.noLiveEnvelope(envelopeID) }
        let id = try await stage(data)
        try ledger.commitPhoto(id, toEnvelope: envelopeID)
        return id
    }

    /// Shrinks and stores the blob and leaves the ledger alone: a composer draft holds the id until Save,
    /// and a draft with no envelope yet has none to name.
    public func stage(_ data: Data) async throws -> String {
        let blob = await Task.detached { PhotoDownscale.shrink(data) }.value
        let id = Self.newID()
        Self.inFlight.insert(id)
        defer { Self.inFlight.remove(id) }
        try await store.put(id: id, blob: blob)
        await afterWrite?()
        return id
    }
}
