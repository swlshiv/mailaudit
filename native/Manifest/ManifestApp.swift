import ManifestKit
import os
import SwiftUI

@main
struct ManifestApp: App {
    @State private var model: PackagesModel?
    @State private var tally: TallyModel?
    @State private var orphaned: OrphanedModel?
    @State private var masthead: MastheadModel?
    @State private var store: LedgerStore?
    @State private var versions: VersionsModel?
    @State private var recent: RecentModel?
    @State private var failure: String?
    @State private var notice: String?
    @State private var handKit: HandKit?
    @State private var photos: PhotoKit?
    @State private var sweeper: PhotoSweeper?
    private let keys = KeyStore(service: "dev.shivinate.manifest", account: "device-key")
    @State private var engine: RulesEngine?
    @State private var sync: SyncClient?
    @State private var gate: PressGate?
    /// Showing, Orders from and "Keep typing", shared by the Packages and Tally models and the Ledger tab.
    @State private var options: ViewOptions
    @Environment(\.scenePhase) private var scenePhase
    private let links = PendingKeyLinks()
    private static let log = Logger(subsystem: "dev.shivinate.manifest", category: "key-link")

    init() {
        Parchment.load()
        Parchment.paintTabBadge()
        // A seeded UI run starts on the default "Keep typing", so a run never reads an earlier one's. Cleared before the read.
        if ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") { UserDefaults.standard.removeObject(forKey: ViewOptions.refocusKey) }
        _options = State(initialValue: ViewOptions())
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model, orphaned: orphaned, tally: tally, masthead: masthead, store: store, options: options, sync: sync, versions: versions, recent: recent, onLedgerChange: { await reloadAll() }, failure: failure, notice: notice, handKit: handKit, photos: photos, width: Self.forcedWidth)
                .environment(\.askLapse, .milliseconds(Self.askLapseMs ?? VersionsModel.defaultLapseMs))
                .background { PressWatcher(gate: gate) }
                .background { if let sweeper, let orphaned { SweepWatcher(sweeper: sweeper, model: orphaned, sync: sync) } }
                .task { await boot() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background, let store { options.leftForeground(in: store) }
                    if phase == .active {
                        if !UITestSync.stale { Task { _ = await sync?.resume() } }
                        Task { await resumeShowing() }
                    }
                }
                .onOpenURL { url in
                    // The key goes to the Keychain and the URL is dropped (native-key-via-url-scheme).
                    // A link that beats the engine waits in the queue until boot is done.
                    Task { await links.receive(url); await applyLinks() }
                }
        }
    }

    /// -ManifestUITestWidth <pt>: frames the root so a narrow device can show a wide case.
    static var forcedWidth: CGFloat? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ManifestUITestWidth"), i + 1 < a.count, let w = Double(a[i + 1]) else { return nil }
        return CGFloat(w)
    }

    /// -ManifestUITestAskLapseMs <ms>: how long an armed Reset, Restore, Clear, Remove or Discard waits before it lapses, for the UI tests that arm
    /// one and are not about the lapse (the real 4000 ms outlasts nothing on a fast Mac and everything on a slow runner).
    static var askLapseMs: Int? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ManifestUITestAskLapseMs"), i + 1 < a.count else { return nil }
        return Int(a[i + 1])
    }

    /// -ManifestUITestSyncStatus <http status>: the sync client runs on a stub that answers that status.
    static var syncStatus: Int? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ManifestUITestSyncStatus"), i + 1 < a.count else { return nil }
        return Int(a[i + 1])
    }

    private static let workerURL = URL(string: "https://manifestnumberone.shivamsemwal01.workers.dev")!

    /// -ManifestUITestSaveState idle|saving|saved|failed: holds the save slot on one state for the run.
    static var pinnedSave: SaveIndicator? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ManifestUITestSaveState"), i + 1 < a.count else { return nil }
        return SaveIndicator.allCases.first { "\($0)" == a[i + 1] }
    }

    /// Logs each outcome, never the key.
    private func applyLinks() async {
        guard let engine else { return }
        for o in await links.ready(engine: engine, store: keys) {
            Self.log.notice("key link: \(String(describing: o))")
            if o == .stored { _ = await sync?.keySaved() }
        }
    }

    private func boot() async {
        do {
            guard let rules = Bundle.main.url(forResource: "rules", withExtension: "js") else { throw CocoaError(.fileNoSuchFile) }
            let e = try RulesEngine(bundleURL: rules)
            let clock = { Date().timeIntervalSince1970 * 1000 }
            let vs = VersionStore(directory: try Self.versionsURL(), now: clock, rulesURL: rules)
            let ledgerURL = try Self.ledgerURL()
            let store = LedgerStore(fileURL: ledgerURL, now: clock, rulesURL: rules, versions: vs)
            self.store = store  // before load: Backup and History must work on a ledger that will not open
            versions = VersionsModel(store: store, versions: vs, lapseMs: Self.askLapseMs ?? VersionsModel.defaultLapseMs)
            if ProcessInfo.processInfo.arguments.contains("-ManifestUITestCorruptVersion") {
                _ = try? vs.put(Data(#"{"mailday":2,"items":[]}"#.utf8), label: "before import")
            }
            versions?.refresh()
            try store.load()
            #if DEBUG  // a Release build has no way to wreck its own ledger
            // Only on a seeded ledger: without -ManifestUITestSeed this would delete the real ledger.json.
            if ProcessInfo.processInfo.arguments.contains("-ManifestUITestLedgerUnwritable"),
               ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") {
                // A directory where the file was: the next save cannot write, so a check-in fails.
                try? FileManager.default.removeItem(at: ledgerURL)
                try? FileManager.default.createDirectory(at: ledgerURL, withIntermediateDirectories: false)
            }
            #endif
            notice = LedgerNotice.damagedLine(dropped: store.droppedCount)
            let m = PackagesModel(engine: e, store: store, options: options)
            try await m.load()
            let t = TallyModel(engine: e, store: store, options: options)
            try await t.load()
            let o = OrphanedModel(engine: e, store: store)
            try await o.load()
            let r = RecentModel(engine: e, store: store)
            try r.enterTab()  // the app opens on Ledger, so the first entry is no tab change
            let mast = MastheadModel(engine: e, store: store, pinned: Self.pinnedSave)
            try await mast.refresh()
            masthead = mast
            engine = e
            // Built in seeded UI runs too, so the controls exist; only the real client moves photos to the Worker.
            let photoFolder = PhotoStore.folder(besideLedger: ledgerURL)
            // As with the versions folder, a seeded run starts with no photos, so it never meets an earlier run's.
            if ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") { try? FileManager.default.removeItem(at: photoFolder) }
            // A file where the folder goes: the store cannot list it, so a photo run reads it as unreadable.
            if UITestSync.photosUnreadable { _ = FileManager.default.createFile(atPath: photoFolder.path, contents: Data()) }
            let photoStore = PhotoStore(folder: photoFolder, engine: e)
            let kit = PhotoKit(store: photoStore, capture: PhotoCapture(store: photoStore, ledger: store))
            let client = startSync(engine: e, store: store, photos: kit, reload: {
                try? await m.load()
                try? await t.load()
                try? await o.load()
                try? await mast.refresh()
                try? await r.refresh()
            })
            sweeper = PhotoSweeper(
                photos: photoStore, ledger: store, model: o, syncing: { client?.syncing ?? false },
                sleep: { try? await Task.sleep(for: .milliseconds($0)) })
            handKit = HandKit(hand: HandModel(engine: e, store: store), transit: PastTransitModel(engine: e, store: store))
            model = m
            tally = t
            orphaned = o
            recent = r
            photos = kit
            await applyLinks()
        } catch {
            failure = "The ledger could not be opened. \(error)"
        }
    }

    /// A UI test run without -ManifestUITestSyncStatus has no sync client, so it stays off the network.
    private func startSync(engine: RulesEngine, store: LedgerStore, photos: PhotoKit, reload: @escaping @MainActor () async -> Void) -> SyncClient? {
        let sleep: @Sendable (Int) async -> Void = { try? await Task.sleep(for: .milliseconds($0)) }
        let client: SyncClient
        // The web pushes photos after each sync (pushPhotos in src/app.jsx). Nothing to push in a stubbed or seeded run.
        var pushPhotos: @MainActor () async -> Void = {}
        let stale = UITestSync.stale
        if Self.syncStatus != nil || stale {
            let url = URL(string: "https://sync.test.invalid")!
            let session = StatusURLProtocol.session(status: Self.syncStatus ?? StatusURLProtocol.silent)
            let keys = KeyStore.memory(holding: UITestSync.noKey ? nil : "ui-test-made-up-key")
            client = SyncClient(baseURL: url, session: session, keys: keys, store: store, engine: engine, sleep: sleep)
            if UITestSync.photosUnreadable {
                let transport = HTTPPhotoTransport(baseURL: url, session: session, keys: keys, engine: engine)
                let photoSync = PhotoSync(store: photos.store, transport: transport, engine: engine)
                pushPhotos = { await photos.run.run(push: photoSync, ledger: store) }
            }
        } else if ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") {
            return nil
        } else {
            // Ephemeral: the Worker sends no Cache-Control, so a shared session would cache ledger replies on disk.
            client = SyncClient(baseURL: Self.workerURL, session: URLSession(configuration: .ephemeral), keys: keys, store: store, engine: engine, sleep: sleep)
            client.socket = URLSessionSyncSocket(baseURL: Self.workerURL)
            client.photoStore = photos.store
            // Ephemeral for the same reason as the ledger session: photo replies must not be cached on disk.
            let transport = HTTPPhotoTransport(baseURL: Self.workerURL, session: URLSession(configuration: .ephemeral), keys: keys, engine: engine)
            let photoSync = PhotoSync(store: photos.store, transport: transport, engine: engine)
            client.photoSync = photoSync
            client.onPhotoPull = { photos.pulled($0) }
            pushPhotos = { await photos.push(photoSync, ledger: store) }
        }
        // A seeded UI run starts without a saved time, as it starts with no saved versions, so a run never reads an earlier one's.
        if ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") { UserDefaults.standard.removeObject(forKey: SyncClient.lastSyncKey) }
        if stale { UserDefaults.standard.set((Date().timeIntervalSince1970 - 2 * 86_400) * 1000, forKey: SyncClient.lastSyncKey) }
        client.persistLastSync(in: .standard)
        let pressGate = PressGate(engine: engine, now: { Date().timeIntervalSince1970 * 1000 }, sleep: sleep)
        client.pressGate = pressGate
        let push = pushPhotos
        client.onApplied = {
            await reload()
            await push()
        }
        gate = pressGate
        sync = client
        client.connect()
        // The stale test needs a run where nothing agrees and nothing fails, so it makes no first call.
        if !stale {
            Task {
                _ = await client.pull()
                await push()
            }
        }
        return client
    }

    /// Coming back after a real absence starts Showing over, and only Showing: the query and the reveals stay
    /// (ruled-head-resume-is-reopening). ViewOptions decides it, against the store's clock.
    private func resumeShowing() async {
        guard let store, let engine, (try? await options.returnedToForeground(in: store, engine: engine)) == true else { return }
        await showingChanged()
    }

    /// Showing changed: both lists end their sticky lines and filter again, in the order they hold. A failed read keeps the
    /// rows on screen, and the tab reads them again, and says so, when it next comes on screen.
    private func showingChanged() async {
        try? await model?.showingChanged()
        try? await tally?.viewOpened()
    }

    /// A reset or restore changed the ledger: every view reads it again.
    private func reloadAll() async {
        // A restore or a Reset ends the held Mark all Undo; a Worker apply (startSync's reload) does not.
        model?.endBulkUndo()
        tally?.endBulkUndo()
        try? await model?.load()
        try? await tally?.load()
        try? await orphaned?.load()
        try? await masthead?.refresh()
        try? await recent?.refresh()
    }

    /// With -ManifestUITestSeed the version store starts empty, so a run never counts an earlier one.
    private static func versionsURL() throws -> URL {
        let fm = FileManager.default
        let url = VersionStore.folder(besideLedger: try ledgerURL())
        if ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") { try? fm.removeItem(at: url) }
        return url
    }

    /// The fixture file a test seeds from: the argument after -ManifestUITestSeed when it is a file name,
    /// else ledger.json. The tests pass other flags right after the seed flag, so a dash is not a name.
    private static func seedResource() -> (name: String, ext: String) {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-ManifestUITestSeed"), i + 1 < args.count, !args[i + 1].hasPrefix("-") else {
            return ("ledger", "json")
        }
        let file = args[i + 1] as NSString
        return (file.deletingPathExtension, file.pathExtension)
    }

    /// With -ManifestUITestSeed the ledger is a fresh copy of the bundled fake fixture.
    private static func ledgerURL() throws -> URL {
        let fm = FileManager.default
        let dir = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let url = dir.appending(path: "ledger.json")
        if ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed") {
            let (name, ext) = seedResource()
            guard let seed = Bundle.main.url(forResource: name, withExtension: ext) else { throw CocoaError(.fileNoSuchFile) }
            try? fm.removeItem(at: url)
            try fm.copyItem(at: seed, to: url)
        } else if !fm.fileExists(atPath: url.path) {
            try Data(#"{"mailday":1,"items":[]}"#.utf8).write(to: url)
        }
        return url
    }
}

/// Runs the photo sweep where the web's sweep effect re-runs (src/app.jsx): at load, and when a composer
/// closes, an Undo ends, a sync finishes or the ledger's photos change. Each change cancels the wait before it.
private struct SweepWatcher: View {
    let sweeper: PhotoSweeper
    let model: OrphanedModel
    let sync: SyncClient?

    private struct Key: Equatable {
        let photos: [String]
        let undo, composing, syncing: Bool
    }

    var body: some View {
        let key = Key(
            photos: model.envelopes.flatMap(\.photos), undo: model.undo != nil,
            composing: model.composing != nil, syncing: sync?.syncing ?? false)
        Color.clear.task(id: key) { await sweeper.schedule() }
    }
}
