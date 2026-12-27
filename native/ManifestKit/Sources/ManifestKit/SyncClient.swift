import CryptoKit
import Foundation
import Observation

/// How one sync call ended. The cases mirror the web's syncStatus codes plus the
/// states only a client has (native-reply-waits-generation).
public enum SyncOutcome: Equatable, Sendable {
    case applied, empty, noKey, noAccess, tooBig, badShape, unknown, backingOff, stopped
}

/// The Worker's `/ledger` over HTTP, its `/ws` socket and the press gate that holds a reply. The
/// status map, the timeout, the backoff and the press verdict come from the rules bundle
/// (rules-run-in-javascriptcore); the merge stays on the Worker.
@MainActor @Observable
public final class SyncClient {
    /// nil, or the failure's syncStatus code: "unknown", "too-big", "no-access", "bad-shape".
    public private(set) var advisory: String?
    /// Delay of the pending retry; nil when none.
    public private(set) var retryInMs: Int?
    /// The newest rev of a reply the client adopted. A reply dropped for an edit does not move it, or
    /// its change would never be fetched. It never moves back.
    public private(set) var rev: Int?
    /// The `stats` of the last adopted reply; nil when that reply carried none.
    public private(set) var stats: [String: Int]?
    /// The merge sentence for the stats of the last adopted reply (mergeSummary in the rules bundle).
    /// nil when that reply carried no stats, or a merge that added and removed nothing, or the bundle failed.
    public private(set) var mergeNotice: String?

    /// Milliseconds since 1970 when a call last agreed with the Worker: an adopted reply, or a 404 from a healthy server
    /// with nothing stored. nil until then. A failure leaves it alone, and it never moves back (web workerSyncedAt, Math.max).
    public private(set) var lastSyncAt: Double?
    /// Called with each new lastSyncAt, so the app can keep it across a relaunch. Nothing is stored here.
    public var onLastSync: (@MainActor (Double) -> Void)?

    /// Whether a key is saved, looked at when the client is built and when a key is saved. nil: the Keychain
    /// could not be read, which is not "no key".
    public private(set) var hasKey: Bool?
    /// SYNC_STALE_MS from the rules bundle. nil until it is read, or if it cannot be: then nothing is stale.
    private var staleMs: Double?

    /// The one answer to "what is wrong with sync": the advisory line and the Ledger Sync row both read it.
    /// The stale state has no timer, as on the web: it is seen when something else redraws.
    public func lineCode(panelOpen: Bool, photosUnreadable: Bool) -> String? {
        SyncLine.code(advisory: advisory, photosUnreadable: photosUnreadable, hasKey: hasKey, panelOpen: panelOpen,
                      lastSyncAt: lastSyncAt, now: Date().timeIntervalSince1970 * 1000, staleMs: staleMs ?? .infinity)
    }

    private func lookForKey() {
        do { hasKey = try keys.key() != nil } catch { hasKey = nil }
    }

    /// Where the Worker stands, read on demand (src/app.jsx serverStatus). The web's ladder, first match wins.
    public var serverState: SyncServerState {
        let key: String?
        do { key = try keys.key() } catch { return .notChecked }  // could not look is not no key
        if key == nil { return .noKey }
        switch advisory {
        case "no-access": return .refused
        case "bad-shape": return .badShape
        case "too-big": return .tooBig
        case nil: return .connected
        default: return .unreachable
        }
    }

    /// The Server line of the Sync panel.
    public var serverStatus: String { serverState.text }

    /// The defaults key of lastSyncAt. It is frozen (native-files-are-frozen): renaming it drops every saved time.
    public static let lastSyncKey = "dev.shivinate.manifest.lastSyncAt"

    /// Keeps lastSyncAt across a relaunch, as the web keeps workerSyncedAt: reads it back now, and writes each new one.
    public func persistLastSync(in defaults: UserDefaults) {
        lastSyncAt = defaults.object(forKey: Self.lastSyncKey) as? Double
        onLastSync = { defaults.set($0, forKey: Self.lastSyncKey) }
    }

    /// nil: no press holds a reply.
    public var pressGate: PressGate?
    /// nil: connect() does nothing.
    public var socket: (any SyncSocket)?
    /// Read by the server apply (PhotoIds.kept).
    public var photoStore: PhotoStore?
    /// nil: no photo fetch.
    public var photoSync: PhotoSync?
    /// Called with the report of each photo pull, before the reply is applied. A reply that names no photo makes no pull and no call.
    public var onPhotoPull: (@MainActor (PhotoSyncReport) -> Void)?
    /// True while any call is out: a run() in flight, or the retry's POST. Derived from what is out, never a flag
    /// set and cleared per call, because run() lets calls overlap and the retry's POST runs outside run(). The
    /// photo sweep reads it.
    public var syncing: Bool { !inflight.isEmpty || retryOut }
    /// Runs after a reply was adopted, so the screens read the new ledger.
    public var onApplied: (@MainActor () async -> Void)?

    private let link: WorkerLink
    private let keys: KeyStore
    private let store: LedgerStore
    private let engine: RulesEngine
    private let sleep: @Sendable (Int) async -> Void

    /// The user data the last adopted reply carried. Starts empty, so on a fresh start
    /// everything the file holds counts as not carried yet.
    private var carried: [String: Any] = [:]
    private var failures = 0
    /// A digest of the key the Worker refused with a 401, never the key (the-token-is-a-credential).
    /// A call made with that same key stops; a different saved key lifts it.
    private var refusedKey: SHA256.Digest?
    private var sentKey: SHA256.Digest?
    private var retryTask: Task<Void, Never>?
    private var inflight: [UUID: Task<SyncOutcome, Never>] = [:]
    /// The retry's POST is out. A retry that is only waiting for its delay is not.
    private var retryOut = false
    /// The newest rev heard while a call was out. One GET follows that call if its reply is older.
    private var heardRev = 0
    private var socketTask: Task<Void, Never>?
    /// Starts the client's tasks. A debug build holds the unended ones, cancelled ones included, for drain(). `inflight` holds the calls.
    private let own = OwnTasks()
    /// The POST timer. Set at the first local save of a burst and not moved by later ones; nil once it
    /// fires (sync-runs-itself, auto-apply-happens-now).
    private var postTask: Task<Void, Never>?

    public init(
        baseURL: URL, session: URLSession, keys: KeyStore, store: LedgerStore,
        engine: RulesEngine, sleep: @escaping @Sendable (Int) async -> Void
    ) {
        self.link = WorkerLink(baseURL: baseURL, session: session, engine: engine)
        self.keys = keys
        self.store = store
        self.engine = engine
        self.sleep = sleep
        store.onLocalSave = { [weak self, own = self.own] in own.start { [weak self] in self?.armPost() } }
        lookForKey()
        Task { [weak self] in self?.staleMs = (try? await engine.constant("SYNC_STALE_MS")).flatMap { Double($0) } }
    }

    /// SYNC_POST_MS after a local save, one POST. A save while the timer waits does not move it. If
    /// the constant cannot be read, no timer runs and the next foreground or {rev} frame uploads.
    private func armPost() {
        guard postTask == nil else { return }
        postTask = own.start { [self] in
            guard let ms = (try? await engine.constant("SYNC_POST_MS")).flatMap({ Int($0) }) else { postTask = nil; return }
            await sleep(ms)
            // A stop() cancelled this timer, and a newer one may hold postTask now.
            if Task.isCancelled { return }
            postTask = nil
            _ = await push()
        }
    }

    // MARK: calls

    public func pull() async -> SyncOutcome {
        if stopped() { return .noAccess }
        return await run { await $0.pullFlow(cold: false) }
    }

    public func push() async -> SyncOutcome {
        if stopped() { return .noAccess }
        if retryInMs != nil { return .backingOff }
        return await run { await $0.postFlow(retry: false, cold: false) }
    }

    /// Cancels every call in flight, the photo run, the pending retry, the POST timer and the socket. A stop is not a failure.
    /// A later connect() or call starts again.
    public func stop() {
        for t in inflight.values { t.cancel() }
        cancelRetry()
        socketTask?.cancel()
        socketTask = nil
        postTask?.cancel()
        postTask = nil
        photoSync?.stop()
    }

    /// A key was saved (KeyIntake .stored). It lifts the 401 stop even for the same key, as the web's
    /// saveSyncKey does, clears the failure state, reconnects the socket and pulls. The reply to that
    /// pull applies at once: the person just tapped Save, and a press must not hold it.
    public func keySaved() async -> SyncOutcome {
        lookForKey()
        refusedKey = nil
        failures = 0
        advisory = nil
        cancelRetry()
        connect()
        return await run { await $0.pullFlow(cold: true) }
    }

    /// scenePhase became active: the old connection may be dead without saying so, and the ledger may
    /// have moved while the app was away. One GET, whatever rev is held.
    public func resume() async -> SyncOutcome {
        connect()
        return await pull()
    }

    /// One frame from /ws. Only `{"rev": <integer>}` counts. A rev above the held rev starts one GET
    /// and returns its outcome. It returns nil and starts nothing when the rev is not newer, when the
    /// 401 stop is in force, or when a call is out: then the rev is remembered, and one GET follows
    /// that call if its reply is older.
    public func receive(socketMessage text: String) async -> SyncOutcome? {
        guard let heard = Self.rev(in: text), !stopped(),
              (try? await engine.call("isNewRev", "[\(rev ?? 0),\(heard)]")) == "true" else { return nil }
        if !inflight.isEmpty || retryOut {
            heardRev = max(heardRev, heard)
            return nil
        }
        return await pull()
    }

    private static func rev(in text: String) -> Int? {
        guard let obj = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
              let n = obj["rev"] as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return Int(exactly: n.doubleValue)
    }

    /// Starts the socket loop and replaces one that runs: a key is read at each connection. When a
    /// connection ends, the loop waits backoffMs(n) and runs it again. No key, a 401 stop or a
    /// stop() ends the loop.
    public func connect() {
        socketTask?.cancel()
        guard let socket else { socketTask = nil; return }
        socketTask = own.start { await self.socketLoop(socket) }
    }

    /// n counts the connections that ended since the last one that opened.
    private func socketLoop(_ socket: any SyncSocket) async {
        var attempt = 0
        while !Task.isCancelled {
            guard !stopped(), let key = (try? keys.key()) ?? nil else { return }
            let opened = OpenedFlag()
            await socket.run(
                key: key, opened: { opened.set() },
                message: { [weak self, own = self.own] text in own.start { [weak self] in _ = await self?.receive(socketMessage: text) } })
            if Task.isCancelled || stopped() { return }
            if opened.value { attempt = 0 }
            guard let ms = await backoff(attempt) else { return }
            attempt += 1
            await sleep(ms)
        }
    }

    private final class OpenedFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var on = false
        var value: Bool { lock.withLock { on } }
        func set() { lock.withLock { on = true } }
    }

    private func stopped() -> Bool {
        guard let refusedKey else { return false }
        if let now = (try? keys.key()) ?? nil, Self.digest(now) != refusedKey { self.refusedKey = nil; return false }
        return true
    }

    private static func digest(_ key: String) -> SHA256.Digest { SHA256.hash(data: Data(key.utf8)) }

    private func run(_ work: @escaping @MainActor (SyncClient) async -> SyncOutcome) async -> SyncOutcome {
        let id = UUID()
        let task = Task { await work(self) }
        inflight[id] = task
        let outcome = await task.value
        inflight[id] = nil
        // A rev heard while this call was out may be newer than its reply. Look once more.
        if outcome == .applied, inflight.isEmpty, !retryOut, heardRev > (rev ?? 0) {
            heardRev = 0
            own.start { _ = await self.pull() }
        }
        return outcome
    }

    /// Waits for the press gate. False when a stop cancelled the wait. The wait comes before the
    /// generation check, so a tap that lands during the hold is found by it and posted
    /// (native-reply-waits-generation). A cold reply waits for nothing.
    private func pressClear(cold: Bool) async -> Bool {
        if !cold { await pressGate?.waitClear() }
        return !Task.isCancelled
    }

    /// The server apply: every photo id the reply names stays, whatever this device holds
    /// (photo-ids-restore-keep-if-known). Done as the reply arrives, so nothing waits between the
    /// generation check and the adopt.
    private func keepingPhotoIds(_ ledger: [String: Any]) async -> [String: Any] {
        guard var envelopes = ledger["envelopes"] as? [[String: Any]] else { return ledger }
        let held = await photoStore?.heldIds()
        for i in envelopes.indices {
            if let ids = envelopes[i]["photos"] as? [String] { envelopes[i]["photos"] = PhotoIds.kept(ids, held: held, on: .sync) }
        }
        var out = ledger
        out["envelopes"] = envelopes
        return out
    }

    /// Fetches the blobs the reply's live envelopes name, before the reply reaches the ledger
    /// (pull-fetches-photos-before-apply). The report goes to onPhotoPull only: a photo failure changes neither
    /// the outcome nor the advisory (photo-errors-never-hit-pushstate). Duplicates LedgerStore.photoIDs() over the raw reply
    /// (live is deletedAt == nil, each id once, in envelope order), because the reply is not in the store yet.
    private func fetchPhotos(of ledger: [String: Any]) async {
        var seen = Set<String>()
        let ids = (ledger["envelopes"] as? [[String: Any]] ?? [])
            .filter { $0["deletedAt"] == nil }
            .flatMap { PhotoIds.strings($0["photos"]) }
            .filter { seen.insert($0).inserted }
        guard !ids.isEmpty, let photoSync else { return }
        // Bound first: optional chaining would skip the pull when no hook is set.
        let report = await photoSync.pull(referenced: ids)
        onPhotoPull?(report)
    }

    // MARK: draining

#if DEBUG

    /// A loop a test holds waiting (its sleep not released, its connection open), so drain() must not wait for it.
    enum Parked { case post, retry, socket }

    /// Returns once no call is out and every task the client started has ended, so that "no request happened" is
    /// judged after the client has nothing left to do. A cancelled task is waited for too: release its sleep first.
    /// `parked` leaves out only the current post timer, retry or socket loop. A task that never ends keeps this
    /// waiting, so the caller caps it. The app calls none.
    func drain(parked: Set<Parked> = []) async {
        while true {
            let held = parked.compactMap { handle($0) }
            let tasks = own.running.filter { !held.contains($0) }
            let calls = Array(inflight.values)
            if tasks.isEmpty && calls.isEmpty { return }
            for t in tasks { await t.value }
            for t in calls { _ = await t.value }
            // run() clears its entry, and may start a follow-up, after its task has ended.
            await Task.yield()
        }
    }

    private func handle(_ parked: Parked) -> Task<Void, Never>? {
        switch parked {
        case .post: postTask
        case .retry: retryTask
        case .socket: socketTask
        }
    }
#endif

    /// Starts tasks. A debug build, which the tests are, also holds the unended ones. Locked, so a task counts from the moment
    /// a caller off the main actor starts it.
    private final class OwnTasks: @unchecked Sendable {
#if DEBUG
        private let lock = NSLock()
        private var tasks: [UUID: Task<Void, Never>] = [:]

        var running: [Task<Void, Never>] { lock.withLock { Array(tasks.values) } }
#endif

        @discardableResult
        func start(_ body: @escaping @MainActor @Sendable () async -> Void) -> Task<Void, Never> {
#if DEBUG
            let id = UUID()
            // The lock is held until the task is stored, so its removal cannot run first.
            lock.lock()
            defer { lock.unlock() }
            let task = Task { @MainActor in
                await body()
                self.end(id)
            }
            tasks[id] = task
            return task
#else
            return Task { @MainActor in await body() }
#endif
        }

#if DEBUG
        private func end(_ id: UUID) { lock.withLock { tasks[id] = nil } }
#endif
    }

    // MARK: flows

    private func pullFlow(cold: Bool) async -> SyncOutcome {
        let gen = store.generation
        switch await send("GET", body: nil) {
        case .noKey: return .noKey
        case .stopped: return .stopped
        case .failed(let code): return await failed(code, retry: false)
        case .ledger(let answer):
            let reply = Answer(ledger: await keepingPhotoIds(answer.ledger), rev: answer.rev, stats: answer.stats)
            await fetchPhotos(of: reply.ledger)
            guard await pressClear(cold: cold) else { return .stopped }
            // A reply that arrives over an edit, or over data no reply has carried, is not
            // adopted: the POST sends that data and the Worker's merge answers (imports-merge-never-replace).
            if store.generation != gen || !same(store.userData(), carried) { return await postFlow(retry: false, cold: cold) }
            return await adopt(reply, fromPost: false, retry: false)
        case .empty:
            if holdsUserData() { return await postFlow(retry: false, cold: cold) }
            succeeded(fromPost: false)
            return .empty
        }
    }

    private func postFlow(retry: Bool, cold: Bool) async -> SyncOutcome {
        while true {
            let gen = store.generation
            guard let body = try? JSONSerialization.data(withJSONObject: ["ledger": store.snapshot()]) else {
                return await failed("unknown", retry: retry)
            }
            switch await send("POST", body: body) {
            case .noKey: return .noKey
            case .stopped: return .stopped
            case .failed(let code): return await failed(code, retry: retry)
            case .empty: return await failed("unknown", retry: retry)  // the Worker answers a POST with no 404
            case .ledger(let answer):
                let reply = Answer(ledger: await keepingPhotoIds(answer.ledger), rev: answer.rev, stats: answer.stats)
                await fetchPhotos(of: reply.ledger)
                guard await pressClear(cold: cold) else { return .stopped }
                // The ledger changed while the POST was out, or during the hold: the reply is old. POST again.
                if store.generation != gen { continue }
                return await adopt(reply, fromPost: true, retry: retry)
            }
        }
    }

    private func adopt(_ reply: Answer, fromPost: Bool, retry: Bool) async -> SyncOutcome {
        do {
            try store.adopt(JSONSerialization.data(withJSONObject: reply.ledger))
        } catch {
            return await failed("unknown", retry: retry)
        }
        carried = store.userData()
        if let r = reply.rev { rev = max(rev ?? 0, r) }
        stats = reply.stats
        mergeNotice = await notice(for: reply.stats)
        succeeded(fromPost: fromPost)
        if let onApplied { own.start { await onApplied() } }
        return .applied
    }

    /// The web's gate (`changed` in src/app.jsx): a merge that added and removed nothing has no sentence.
    /// A bundle failure leaves no notice and never fails the apply.
    private func notice(for stats: [String: Int]?) async -> String? {
        guard let stats else { return nil }
        let kinds = ["itemsAdded", "checkInsAdded", "envelopesAdded", "checkInsRemoved", "envelopesRemoved",
                     "stampsRemoved", "stampsAdded"]
        guard kinds.reduce(0, { $0 + (stats[$1] ?? 0) }) > 0,
              let args = try? JSONSerialization.data(withJSONObject: [stats] as [Any]),
              let out = try? await engine.call("mergeSummary", String(decoding: args, as: UTF8.self)),
              let text = (try? JSONSerialization.jsonObject(with: Data(out.utf8), options: .fragmentsAllowed)) as? String
        else { return nil }
        return text
    }

    private func holdsUserData() -> Bool {
        let d = store.userData()
        return ["received", "stamps"].contains { !((d[$0] as? [String: Any]) ?? [:]).isEmpty }
            || !((d["envelopes"] as? [Any]) ?? []).isEmpty
    }

    private func same(_ a: [String: Any], _ b: [String: Any]) -> Bool {
        // The four fields are always present after a load, so an empty carried map matches a store with no user data.
        func norm(_ d: [String: Any]) -> NSDictionary {
            var out = d
            for k in ["received", "receivedAt", "checkedInAt", "stamps"] where out[k] == nil { out[k] = [String: Any]() }
            if out["envelopes"] == nil { out["envelopes"] = [Any]() }
            return out as NSDictionary
        }
        return norm(a).isEqual(norm(b))
    }

    // MARK: state

    private func succeeded(fromPost: Bool) {
        // After a 413 only a good POST clears the size state.
        if fromPost || advisory != "too-big" {
            clearBackoff()
            let now = Date().timeIntervalSince1970 * 1000
            let at = max(lastSyncAt ?? 0, now)
            lastSyncAt = at
            onLastSync?(at)
        }
    }

    private func clearBackoff() {
        cancelRetry()
        failures = 0
        advisory = nil
    }

    private func cancelRetry() {
        retryTask?.cancel()
        retryTask = nil
        retryInMs = nil
    }

    /// Records a failure and schedules the retry. A 401 stops this client and a 400
    /// schedules nothing. A call made while a retry is pending leaves that retry alone.
    private func failed(_ code: String, retry: Bool) async -> SyncOutcome {
        advisory = code
        switch code {
        case "no-access":
            refusedKey = sentKey
            cancelRetry()
            return .noAccess
        case "bad-shape":
            cancelRetry()
            return .badShape
        default:
            if retry || retryTask == nil {
                let n = failures
                failures += 1
                if let ms = await backoff(n), !Task.isCancelled {
                    retryInMs = ms
                    startRetry()
                }
            }
            return code == "too-big" ? .tooBig : .unknown
        }
    }

    private func startRetry() {
        guard retryTask == nil else { return }
        retryTask = own.start { [self] in
            while !Task.isCancelled, let ms = retryInMs {
                await sleep(ms)
                if Task.isCancelled { return }
                retryOut = true
                let r = await postFlow(retry: true, cold: false)
                retryOut = false
                if r != .unknown && r != .tooBig && r != .applied { cancelRetry(); return }
            }
        }
    }

    // MARK: wire

    private struct Answer {
        let ledger: [String: Any]
        let rev: Int?
        let stats: [String: Int]?
    }

    private enum Reply {
        case ledger(Answer), empty, failed(String), noKey, stopped
    }

    private func backoff(_ attempt: Int) async -> Int? {
        guard let out = try? await engine.call("backoffMs", "[\(attempt)]") else { return nil }
        return Int(out)
    }

    private func send(_ method: String, body: Data?) async -> Reply {
        guard let key = (try? keys.key()) ?? nil else { return .noKey }
        sentKey = Self.digest(key)
        switch await link.send(key: key, method: method, path: "ledger", body: body, contentType: body == nil ? nil : "application/json") {
        case .stopped: return .stopped
        case .unreachable: return .failed("unknown")
        case .answered(let status, let data):
            switch status {
            case "ok":
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let ledger = obj["ledger"] as? [String: Any]
                else { return .failed("unknown") }
                let stats = (obj["stats"] as? [String: Any])?.compactMapValues { $0 as? Int }
                return .ledger(Answer(ledger: ledger, rev: obj["rev"] as? Int, stats: stats))
            case "empty": return .empty
            default: return .failed(status)
            }
        }
    }
}
