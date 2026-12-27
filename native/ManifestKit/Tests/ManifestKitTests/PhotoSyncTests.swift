// Photo sync tests (lane N10, native-parity-table, listphotos-is-three-valued, photo-sync-cannot-conflict).
//
// Photos sync through the Worker /photos route (worker/core.mjs). This lane builds the photo sync against
// a protocol, PhotoTransport, and leaves the HTTP wiring to lane N4a's client. Debt for the builder to
// record: the HTTP transport (Bearer header, base URL, the 413 line) is not built. Tests use a fake.
//
// What the tests pin, each from the web (src/app.jsx pushPhotos and pullPhotos, src/photo-rules.mjs):
//   - The plan is photoPlan from the rules bundle, over three sets: the referenced ids, the ids this
//     device holds, and the ids the Worker holds. Swift holds no copy of it (rules-run-in-javascriptcore).
//   - GET /photos lists file NAMES such as pho-a.jpg. They go through photoIdFromName before the plan.
//     A name passed as an id would look like a photo the Worker lacks, and upload it again.
//   - An unknown Worker list, or an unreadable local store, changes nothing and reports nothing lost.
//   - A photo over the Worker cap (PhotoTransportError.tooLarge) must not block the ones behind it.
//     Any other upload failure stops the run, and the next run resumes from the set difference.
//     A failed download skips that photo and the rest download (pullPhotos: "one bad fetch
//     shouldn't cost the other eleven").
//   - One run sends at most 25 photos (PHOTO_BATCH).
//   - Stop: the person can stop an upload. It cancels the call in flight, starts no more, and leaves
//     the next run free to resume. A stop with nothing running is not remembered. A Stop while the
//     Worker list is being read ends the run as stopped, not as an unknown list.
//
// Contract the tests name:
//   public enum PhotoTransportError: Error, Equatable, Sendable { case tooLarge }   // a 413
//   public protocol PhotoTransport: Sendable {
//       func list() async throws -> [String]?       // names as GET /photos gives them; nil: unknown
//       func put(name: String, data: Data) async throws   // POST /photos/<name>
//       func get(name: String) async throws -> Data?      // GET /photos/<name>; nil on a 404
//   }
//   public struct PhotoSyncReport: Equatable, Sendable {
//       known, unreadable, stopped, failed: Bool
//       pushed, pulled, lost, tooBig: [String]
//       left: Int            // wanted pushes not made: failed, stopped, over the batch, not tried
//       batch: Int           // the size of this run's batch: min(wanted, 25); set by push and by pull
//   }
//   @MainActor @Observable public final class PhotoSync {
//       public struct Progress: Equatable, Sendable { public init(done: Int, total: Int) }
//       public static let batchSize: Int                       // 25
//       public init(store: PhotoStore, transport: PhotoTransport, engine: RulesEngine)
//       public private(set) var running: Bool
//       public private(set) var progress: Progress?            // while a push runs
//       public func push(referenced: [String]) async -> PhotoSyncReport
//       public func pull(referenced: [String]) async -> PhotoSyncReport
//       public func stop()                                     // cancels the run in flight, if any
//   }

import Foundation
import XCTest
@testable import ManifestKit

struct PhotoFakeNetworkDown: Error {}

/// The Worker, as the sync sees it. An actor, because the test target compiles in Swift 6 mode.
actor PhotoFakeTransport: PhotoTransport {
    enum ListMode { case names, unknown, down, hang }
    /// `.hold` waits in the PhotoCallHold given to setHold, so a test keeps a push out while it makes other calls.
    enum PutMode { case ok, tooLarge, fail, hang, hold }

    private(set) var held: [String: Data]
    private var listMode: ListMode
    private var defaultPut: PutMode
    private var putModes: [String: PutMode]
    private var getFailNames: Set<String>
    private let onPutStart: (@Sendable (String) -> Void)?
    private let onListStart: (@Sendable () -> Void)?
    private var hold: PhotoCallHold?

    private(set) var listCalls = 0
    private(set) var putStarted: [String] = []
    private(set) var putCancelled: [String] = []
    private(set) var getCalls: [String] = []
    private(set) var listCancelled = 0

    /// A put or list in `.hang` mode waits until it is cancelled. This is only a hang guard: a run that Stop
    /// does not cancel ends here and fails by name, so a missing Stop does not hang the suite.
    static let hangCapSeconds = 60

    init(held: [String: Data] = [:], list: ListMode = .names, put: PutMode = .ok,
         putModes: [String: PutMode] = [:], getFailNames: Set<String> = [],
         onPutStart: (@Sendable (String) -> Void)? = nil,
         onListStart: (@Sendable () -> Void)? = nil) {
        self.held = held
        self.listMode = list
        self.defaultPut = put
        self.putModes = putModes
        self.getFailNames = getFailNames
        self.onPutStart = onPutStart
        self.onListStart = onListStart
    }

    func setPut(_ name: String, _ mode: PutMode) { putModes[name] = mode }
    func setDefaultPut(_ mode: PutMode) { defaultPut = mode }
    func setHold(_ hold: PhotoCallHold) { self.hold = hold }

    func list() async throws -> [String]? {
        listCalls += 1
        onListStart?()
        switch listMode {
        case .names: return held.keys.sorted()
        case .unknown: return nil
        case .down: throw PhotoFakeNetworkDown()
        case .hang:
            do { try await Task.sleep(for: .seconds(Self.hangCapSeconds)) } catch {  // time-pinned-ok: a hang guard; a cancel ends it, and reaching its end fails the case
                listCancelled += 1
                throw error
            }
            XCTFail("hang guard: the list call in .hang mode was never cancelled")
            return held.keys.sorted()
        }
    }

    func put(name: String, data: Data) async throws {
        putStarted.append(name)
        onPutStart?(name)
        switch putModes[name] ?? defaultPut {
        case .ok: held[name] = data
        case .tooLarge: throw PhotoTransportError.tooLarge
        case .fail: throw PhotoFakeNetworkDown()
        case .hang:
            do { try await Task.sleep(for: .seconds(Self.hangCapSeconds)) } catch {  // time-pinned-ok: a hang guard; a cancel ends it, and reaching its end fails the case
                putCancelled.append(name)
                throw error
            }
            XCTFail("hang guard: the put of \(name) in .hang mode was never cancelled")
            held[name] = data
        case .hold:
            await hold?.enter()
            held[name] = data
        }
    }

    func get(name: String) async throws -> Data? {
        getCalls.append(name)
        if getFailNames.contains(name) { throw PhotoFakeNetworkDown() }
        return held[name]
    }
}

@MainActor
final class PhotoSyncTests: XCTestCase {
    typealias Kit = PhotoTestKit

    var dir: URL!
    override func setUp() async throws { dir = try Kit.tempDir("n10-sync") }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    // MARK: helpers

    struct Rig {
        let store: PhotoStore
        let sync: PhotoSync
        let fake: PhotoFakeTransport
        let engine: RulesEngine
    }

    func data(_ id: String) -> Data { Data("bytes of \(id)".utf8) }

    /// A Worker file name as the rules bundle makes it, so no extension is written by hand here.
    func fname(_ rig: Rig, _ id: String, _ mime: String = "image/jpeg") async throws -> String {
        try await Kit.fileName(id, mime: mime, engine: rig.engine)
    }

    /// `local` is the ids this device holds. `worker` maps a Worker file name to its bytes.
    func makeRig(local: [String] = [], localPNG: [String] = [], worker: [String: Data] = [:],
                 list: PhotoFakeTransport.ListMode = .names, put: PhotoFakeTransport.PutMode = .ok,
                 putModes: [String: PhotoFakeTransport.PutMode] = [:], getFailNames: Set<String> = [],
                 onPutStart: (@Sendable (String) -> Void)? = nil,
                 onListStart: (@Sendable () -> Void)? = nil,
                 storeFolder: URL? = nil) async throws -> Rig {
        let engine = try Kit.engine()
        let store = PhotoStore(folder: storeFolder ?? dir.appending(path: "photos", directoryHint: .isDirectory), engine: engine)
        for id in local { try await store.put(id: id, blob: PhotoBlob(data: data(id), mime: "image/jpeg")) }
        for id in localPNG { try await store.put(id: id, blob: PhotoBlob(data: data(id), mime: "image/png")) }
        let fake = PhotoFakeTransport(held: worker, list: list, put: put, putModes: putModes,
                                      getFailNames: getFailNames, onPutStart: onPutStart,
                                      onListStart: onListStart)
        return Rig(store: store, sync: PhotoSync(store: store, transport: fake, engine: engine), fake: fake, engine: engine)
    }

    // MARK: the plan

    /// The Worker lists names. pho-a-1.jpg is the photo this device already holds as pho-a-1, so
    /// nothing is uploaded and nothing is fetched.
    func testWorkerNamesGoThroughPhotoIdFromNameBeforeThePlan() async throws {
        let rig = try await makeRig(local: ["pho-a-1"], worker: ["pho-a-1.jpg": data("pho-a-1")])

        let report = await rig.sync.push(referenced: ["pho-a-1"])

        XCTAssertTrue(report.known)
        let started = await rig.fake.putStarted
        XCTAssertEqual(started, [], "a name read as an id uploads the photo the Worker already has")
        XCTAssertEqual(report.pushed, [])
        XCTAssertEqual(report.lost, [])
    }

    /// Push exactly: referenced, held here, missing on the Worker. A blob nothing references is not ours to
    /// publish, and a photo neither side holds is lost. The file name carries the type.
    func testPushSendsOnlyWhatIsReferencedHeldAndMissingOnTheWorker() async throws {
        let rig = try await makeRig(
            local: ["pho-a-1", "pho-c-1"], localPNG: ["pho-b-1"],
            worker: ["pho-a-1.jpg": data("pho-a-1")])

        let report = await rig.sync.push(referenced: ["pho-a-1", "pho-b-1", "pho-d-1"])

        let nameB = try await fname(rig, "pho-b-1", "image/png")
        let started = await rig.fake.putStarted
        XCTAssertEqual(started, [nameB], "only pho-b-1 is referenced, held and missing")
        let worker = await rig.fake.held
        XCTAssertEqual(worker[nameB], data("pho-b-1"), "the bytes sent must be the stored bytes")
        XCTAssertEqual(report.pushed, ["pho-b-1"])
        XCTAssertEqual(report.lost, ["pho-d-1"], "neither side holds pho-d-1")
        XCTAssertTrue(report.known)
        XCTAssertFalse(report.stopped)
        XCTAssertFalse(report.failed)
        XCTAssertEqual(report.left, 0)
    }

    /// listphotos-is-three-valued: a Worker that cannot say (nil, or a throw) is unknown, never empty.
    /// Read as empty, every photo would upload and every missing photo would be lost.
    func testAnUnknownWorkerListChangesNothingAndLosesNothing() async throws {
        for mode in [PhotoFakeTransport.ListMode.unknown, .down] {
            let rig = try await makeRig(local: ["pho-a-1"], list: mode)

            let report = await rig.sync.push(referenced: ["pho-a-1", "pho-gone-1"])

            XCTAssertFalse(report.known, "\(mode): the list was not read")
            XCTAssertEqual(report.pushed, [], "\(mode)")
            XCTAssertEqual(report.lost, [], "\(mode): an unknown list reports nothing lost")
            let started = await rig.fake.putStarted
            let fetched = await rig.fake.getCalls
            XCTAssertEqual(started, [], "\(mode)")
            XCTAssertEqual(fetched, [], "\(mode)")
        }
    }

    /// photo-ids-unreadable-local: a local store that cannot be read is not an empty one. The run
    /// stops before any transfer, and says so.
    func testAnUnreadableLocalStoreStopsBeforeAnyTransfer() async throws {
        let blocked = dir.appending(path: "blocked")
        try Data("a file where the folder should be".utf8).write(to: blocked)
        let rig = try await makeRig(worker: ["pho-w-1.jpg": data("pho-w-1")], storeFolder: blocked)

        let pushed = await rig.sync.push(referenced: ["pho-a-1"])
        let pulled = await rig.sync.pull(referenced: ["pho-w-1"])

        for (what, report) in [("push", pushed), ("pull", pulled)] {
            XCTAssertTrue(report.unreadable, what)
            XCTAssertEqual(report.pushed, [], what)
            XCTAssertEqual(report.pulled, [], what)
            XCTAssertEqual(report.lost, [], what + ": every id would look lost if the store read as empty")
        }
        let started = await rig.fake.putStarted
        let fetched = await rig.fake.getCalls
        XCTAssertEqual(started, [])
        XCTAssertEqual(fetched, [])
    }

    // MARK: failures

    /// One photo over the Worker cap must not block the ones behind it.
    func testAPhotoOverTheCapDoesNotBlockTheOnesBehindIt() async throws {
        let rig = try await makeRig(local: ["pho-a-1", "pho-b-1", "pho-c-1"])
        await rig.fake.setPut(try await fname(rig, "pho-a-1"), .tooLarge)

        let report = await rig.sync.push(referenced: ["pho-a-1", "pho-b-1", "pho-c-1"])

        XCTAssertEqual(report.tooBig, ["pho-a-1"])
        XCTAssertEqual(report.pushed, ["pho-b-1", "pho-c-1"])
        XCTAssertFalse(report.failed, "a photo over the cap is not a failed run")
        XCTAssertEqual(report.left, 0, "a photo over the cap is not left to send")
    }

    /// Any other failure stops the run: do not grind on a Worker that is down. The next run resumes
    /// from the set difference, so nothing sent is sent twice.
    func testAnyOtherFailureStopsTheRunAndTheNextRunResumes() async throws {
        let rig = try await makeRig(local: ["pho-a-1", "pho-b-1", "pho-c-1"])
        let nameB = try await fname(rig, "pho-b-1")
        await rig.fake.setPut(nameB, .fail)
        let refs = ["pho-a-1", "pho-b-1", "pho-c-1"]

        let first = await rig.sync.push(referenced: refs)

        XCTAssertEqual(first.pushed, ["pho-a-1"])
        XCTAssertTrue(first.failed)
        XCTAssertFalse(first.stopped, "a failure is not a Stop")
        XCTAssertEqual(first.left, 2, "pho-b-1 failed and pho-c-1 was never tried")
        let started = await rig.fake.putStarted
        XCTAssertEqual(started.count, 2, "the run must not try pho-c-1 after the failure")

        await rig.fake.setPut(nameB, .ok)
        let second = await rig.sync.push(referenced: refs)

        XCTAssertEqual(second.pushed, ["pho-b-1", "pho-c-1"], "the next run sends only what is missing")
        XCTAssertFalse(second.failed)
    }

    /// One run sends at most 25, so a first backfill cannot sit uploading for minutes.
    func testOneRunSendsAtMostTwentyFivePhotos() async throws {
        let ids = (1...27).map { "pho-n-\($0)" }
        let rig = try await makeRig(local: ids)
        XCTAssertEqual(PhotoSync.batchSize, 25)

        let first = await rig.sync.push(referenced: ids)

        XCTAssertEqual(first.pushed, Array(ids.prefix(25)))
        XCTAssertEqual(first.left, 2)
        let second = await rig.sync.push(referenced: ids)
        XCTAssertEqual(second.pushed, Array(ids.suffix(2)), "the next run sends the rest")
        XCTAssertEqual(second.left, 0)
    }

    /// The report names the batch its run took, so a screen can say how many a run sent (PHOTO_BATCH).
    /// A run with nothing left to send names an empty batch.
    func testTheReportNamesItsRunsBatch() async throws {
        let ids = (1...27).map { "pho-n-\($0)" }
        let rig = try await makeRig(local: ids)

        let first = await rig.sync.push(referenced: ids)
        XCTAssertEqual(first.batch, 25, "a run over the cap names the batch it took")
        let second = await rig.sync.push(referenced: ids)
        XCTAssertEqual(second.batch, 2, "the last two make the next batch")
        let third = await rig.sync.push(referenced: ids)
        XCTAssertEqual(third.batch, 0, "a run with nothing left to send names an empty batch")
    }

    /// A pull's report names its batch too.
    func testAPullNamesItsBatch() async throws {
        let rig = try await makeRig(
            worker: ["pho-b-1.jpg": data("pho-b-1"), "pho-c-1.jpg": data("pho-c-1")])

        let report = await rig.sync.pull(referenced: ["pho-b-1", "pho-c-1"])

        XCTAssertEqual(report.batch, 2, "two photos were wanted, so the batch holds two")
        XCTAssertEqual(report.pulled, ["pho-b-1", "pho-c-1"])
    }

    // MARK: Stop

    /// The photo upload has Stop. It cancels the call in flight, starts no more, and says it stopped.
    /// Nothing is marked sent, and the next run sends everything.
    func testStopCancelsTheUploadInFlightAndStartsNoMore() async throws {
        let started = expectation(description: "the first put began")
        started.assertForOverFulfill = false
        let ids = ["pho-a-1", "pho-b-1", "pho-c-1"]
        let rig = try await makeRig(local: ids, put: .hang, onPutStart: { _ in started.fulfill() })
        let first = try await fname(rig, "pho-a-1")

        let run = Task { await rig.sync.push(referenced: ids) }
        await fulfillment(of: [started], timeout: 3)  // a timeout fails the test by itself
        XCTAssertTrue(rig.sync.running, "a Stop control shows only while an upload runs")
        XCTAssertEqual(rig.sync.progress, PhotoSync.Progress(done: 0, total: 3))

        rig.sync.stop()
        let report = await run.value

        XCTAssertTrue(report.stopped)
        XCTAssertFalse(report.failed, "a Stop is not a failure")
        XCTAssertEqual(report.pushed, [])
        XCTAssertEqual(report.left, 3)
        XCTAssertFalse(rig.sync.running)
        let begun = await rig.fake.putStarted
        let cancelled = await rig.fake.putCancelled
        XCTAssertEqual(begun, [first], "no second put may start after Stop")
        XCTAssertEqual(cancelled, [first], "the call in flight must be told to stop")

        await rig.fake.setDefaultPut(.ok)
        let again = await rig.sync.push(referenced: ids)

        XCTAssertEqual(again.pushed, ids, "after a Stop the next run sends everything")
        XCTAssertFalse(again.stopped)
        XCTAssertFalse(rig.sync.running)
    }

    /// A Stop with nothing running does nothing, and does not cancel the run that comes next.
    func testStopWithNothingRunningIsNotRemembered() async throws {
        let rig = try await makeRig(local: ["pho-a-1"])

        rig.sync.stop()
        let report = await rig.sync.push(referenced: ["pho-a-1"])

        XCTAssertEqual(report.pushed, ["pho-a-1"])
        XCTAssertFalse(report.stopped)
    }

    /// A Stop while the Worker list is being read cancels that call. The run ends as stopped, not as an
    /// unknown list (known is false either way, so only `stopped` tells the person what happened), and
    /// no photo moves. Push and pull share the survey, so both are run.
    func testStopDuringTheListEndsTheRunAsStopped() async throws {
        for pull in [false, true] {
            let what = pull ? "pull" : "push"
            let listing = expectation(description: "\(what): the list call began")
            listing.assertForOverFulfill = false
            let rig = try await makeRig(local: ["pho-a-1"], worker: ["pho-w-1.jpg": data("pho-w-1")],
                                        list: .hang, onListStart: { listing.fulfill() })

            let run = Task {
                pull ? await rig.sync.pull(referenced: ["pho-a-1", "pho-w-1"])
                     : await rig.sync.push(referenced: ["pho-a-1", "pho-w-1"])
            }
            await fulfillment(of: [listing], timeout: 3)  // a timeout fails the test by itself
            XCTAssertTrue(rig.sync.running, what)

            rig.sync.stop()
            let report = await run.value

            let cancelled = await rig.fake.listCancelled
            XCTAssertEqual(cancelled, 1, "\(what): the list call in flight must be told to stop")
            XCTAssertTrue(report.stopped, "\(what): a Stop during the list is a Stop")
            XCTAssertFalse(report.failed, "\(what): a Stop is not a failure")
            XCTAssertFalse(report.known, "\(what): the list was not read")
            XCTAssertEqual(report.pushed, [], what)
            XCTAssertEqual(report.pulled, [], what)
            XCTAssertEqual(report.lost, [], what)
            let started = await rig.fake.putStarted
            let fetched = await rig.fake.getCalls
            XCTAssertEqual(started, [], what)
            XCTAssertEqual(fetched, [], what)
            XCTAssertFalse(rig.sync.running, what)
        }
    }

    // MARK: pull

    /// Pull fetches what the Worker holds and this device lacks, by the Worker's own names, and keeps
    /// each type: the type comes back from the file name (mimeFromName).
    func testPullDownloadsWhatTheWorkerHoldsAndThisDeviceLacks() async throws {
        let rig = try await makeRig(
            local: ["pho-a-1"],
            worker: ["pho-a-1.jpg": data("pho-a-1"), "pho-b-1.jpg": data("pho-b-1"), "pho-c-1.png": data("pho-c-1")])

        let report = await rig.sync.pull(referenced: ["pho-a-1", "pho-b-1", "pho-c-1", "pho-d-1"])

        XCTAssertEqual(report.pulled, ["pho-b-1", "pho-c-1"])
        XCTAssertEqual(report.lost, ["pho-d-1"], "neither side holds pho-d-1")
        let fetched = await rig.fake.getCalls
        XCTAssertEqual(fetched, ["pho-b-1.jpg", "pho-c-1.png"], "fetch by the Worker's own names")
        let b = try await rig.store.get(id: "pho-b-1")
        let c = try await rig.store.get(id: "pho-c-1")
        XCTAssertEqual(b, PhotoBlob(data: data("pho-b-1"), mime: "image/jpeg"))
        XCTAssertEqual(c, PhotoBlob(data: data("pho-c-1"), mime: "image/png"))
        let started = await rig.fake.putStarted
        XCTAssertEqual(started, [], "a pull sends nothing")
    }

    /// A failed download skips that photo and the rest download (pullPhotos: one bad fetch must not cost
    /// the others). The failure is the middle photo, so a pull that stops at it shows up as a missing
    /// third. The skipped photo is still wanted, so it is left for the next run. Whether the report also
    /// says `failed` is not pinned: the web shows nothing for a skipped fetch.
    func testAFailedDownloadSkipsThatPhotoAndTheRestDownload() async throws {
        let rig = try await makeRig(
            worker: ["pho-b-1.jpg": data("pho-b-1"), "pho-c-1.jpg": data("pho-c-1"), "pho-d-1.jpg": data("pho-d-1")],
            getFailNames: ["pho-c-1.jpg"])

        let report = await rig.sync.pull(referenced: ["pho-b-1", "pho-c-1", "pho-d-1"])

        XCTAssertEqual(report.pulled, ["pho-b-1", "pho-d-1"], "the photo after the failure still downloads")
        let fetched = await rig.fake.getCalls
        XCTAssertEqual(fetched, ["pho-b-1.jpg", "pho-c-1.jpg", "pho-d-1.jpg"], "every wanted photo is tried")
        let held = await rig.store.heldIds()
        XCTAssertEqual(held, ["pho-b-1", "pho-d-1"], "only the two photos that downloaded are stored")
        XCTAssertEqual(report.left, 1, "the skipped photo is still wanted")
    }

    // MARK: PhotoRun, the state the run screen reads
    //
    // Contract: @MainActor @Observable public final class PhotoRun {
    //     public init()
    //     public private(set) var lost: Set<String>      // a known, readable push's lost ids; a pull never sets it
    //     public private(set) var message: String?       // the line the run shows, or nil
    //     public func apply(push r: PhotoSyncReport)     // lost from r, message = PhotoNotice.pushLine(r)
    //     public func apply(pull r: PhotoSyncReport)     // message = PhotoNotice.pullLine(r); lost untouched
    //     public private(set) var pushing: Bool         // true from the start of run(push:ledger:) until its loop ends
    //     public func run(push sync: PhotoSync, ledger: LedgerStore) async
    //         // while pushing: returns at once and marks one more pass. The running call then runs exactly one more
    //         // push survey over the ledger's then-current photoIDs, however many calls were refused, unless the pass was stopped.
    //         // apply(push:) runs after each pass, so the last pass's report is the one shown.
    // }

    /// A ledger with one live envelope that names `photos`. run(push:ledger:) reads the referenced ids from it.
    func makeLedger(photos: [String]) throws -> LedgerStore {
        let url = dir.appending(path: "ledger.json")
        try Kit.writeLedger(to: url, envelopes: [Kit.liveEnvelope("env-1", photos: photos)])
        let ledger = LedgerStore(fileURL: url, now: { Kit.t0 })
        try ledger.load()
        return ledger
    }

    /// A report with the fields these tests name. Every other field keeps its default.
    func runReport(known: Bool = true, unreadable: Bool = false, pulled: [String] = [], lost: [String] = [],
                   left: Int = 0) -> PhotoSyncReport {
        var r = PhotoSyncReport()
        r.known = known
        r.unreadable = unreadable
        r.pulled = pulled
        r.lost = lost
        r.left = left
        return r
    }

    /// run(push:ledger:) sends the photos the ledger names. A clean run shows no line.
    func testRunPushSendsTheLedgersPhotos() async throws {
        let rig = try await makeRig(local: ["pho-a-1"])
        let ledger = try makeLedger(photos: ["pho-a-1"])
        let run = PhotoRun()

        await run.run(push: rig.sync, ledger: ledger)

        let name = try await fname(rig, "pho-a-1")
        let worker = await rig.fake.held
        XCTAssertEqual(worker[name], data("pho-a-1"), "the photo the ledger names reached the Worker")
        XCTAssertNil(run.message, "a clean run shows no line")
        XCTAssertEqual(run.lost, [], "nothing is lost")
    }

    /// A photo neither side holds is named lost, and a lost photo gets its tile flag, not a line.
    func testRunPushNamesALostPhoto() async throws {
        let rig = try await makeRig()
        let ledger = try makeLedger(photos: ["pho-gone-1"])
        let run = PhotoRun()

        await run.run(push: rig.sync, ledger: ledger)

        XCTAssertEqual(run.lost, ["pho-gone-1"], "neither side holds pho-gone-1")
        XCTAssertNil(run.message, "a lost photo gets its tile flag, not a line")
    }

    /// An unknown Worker list gives the backup line, and names nothing lost.
    func testRunPushOnAnUnknownListGivesTheBackupLine() async throws {
        let rig = try await makeRig(local: ["pho-a-1"], list: .unknown)
        let ledger = try makeLedger(photos: ["pho-a-1"])
        let run = PhotoRun()

        await run.run(push: rig.sync, ledger: ledger)

        XCTAssertEqual(run.message,
                       "Some photos are not backed up yet. They stay on this device and sync again on their own.",
                       "an unknown list gets the backup line")
        XCTAssertEqual(run.lost, [], "an unknown list names nothing lost")
    }

    /// Both runs set `unreadable` from the report, and clear it when a later run reads. A pull gives no line for it.
    func testBothRunsSetAndClearUnreadable() {
        let run = PhotoRun()
        run.apply(push: runReport(unreadable: true))
        XCTAssertTrue(run.unreadable, "an unreadable push sets it")
        run.apply(pull: runReport())
        XCTAssertFalse(run.unreadable, "a readable pull clears it")
        run.apply(pull: runReport(unreadable: true))
        XCTAssertTrue(run.unreadable, "an unreadable pull sets it")
        XCTAssertNil(run.message, "a pull gives no line for it")
        run.apply(push: runReport())
        XCTAssertFalse(run.unreadable, "a readable push clears it")
    }

    /// apply(push:) takes the lost set from a known, readable run only. An unknown list or an unreadable store
    /// names nothing lost, so the set from an earlier run goes.
    func testApplyPushTakesTheLostSetOnlyFromAKnownReadableRun() {
        let run = PhotoRun()
        run.apply(push: runReport(lost: ["pho-x-1"]))
        XCTAssertEqual(run.lost, ["pho-x-1"], "a known, readable run names its lost photos")

        run.apply(push: runReport(known: false, lost: ["pho-x-1"]))
        XCTAssertEqual(run.lost, [], "an unknown list names nothing lost, so the earlier set goes")
        XCTAssertEqual(run.message,
                       "Some photos are not backed up yet. They stay on this device and sync again on their own.",
                       "an unknown list gets the backup line")

        run.apply(push: runReport(unreadable: true, lost: ["pho-x-1"]))
        XCTAssertEqual(run.lost, [], "an unreadable store names nothing lost")
    }

    /// apply(pull:) shows the pull's own line and never touches the lost set: a pull names no photo as lost.
    func testApplyPullLeavesTheLostSetAlone() {
        let run = PhotoRun()
        run.apply(push: runReport(lost: ["pho-a-1"]))
        XCTAssertEqual(run.lost, ["pho-a-1"], "setup: the push named pho-a-1 lost")

        run.apply(pull: runReport(pulled: ["pho-b-1"], lost: ["pho-c-1"], left: 2))

        XCTAssertEqual(run.lost, ["pho-a-1"], "a pull names no photo as lost, so the push's set stands")
        XCTAssertEqual(run.message, "2 more will arrive on the next sync.", "the pull shows its own line")
    }

    // MARK: PhotoRun, a push asked for while one is out

    /// A push asked for while one is out is not dropped. The running call makes one more pass over the ledger as it is
    /// then, so a photo saved mid-push is sent without waiting for the next sync.
    func testAPhotoAddedMidPushIsSentByTheRunningCallsSecondPass() async throws {
        let rig = try await makeRig(local: ["pho-a-1", "pho-b-1"])
        let ledger = try makeLedger(photos: ["pho-a-1"])
        let nameA = try await fname(rig, "pho-a-1")
        let nameB = try await fname(rig, "pho-b-1")
        let hold = PhotoCallHold()
        await rig.fake.setHold(hold)
        await rig.fake.setPut(nameA, .hold)
        let run = PhotoRun()

        let first = Task { await run.run(push: rig.sync, ledger: ledger) }
        await hold.awaitEntry()
        await run.run(push: rig.sync, ledger: ledger)
        try ledger.commitPhoto("pho-b-1", toEnvelope: "env-1")
        hold.release()
        await first.value

        let lists = await rig.fake.listCalls
        XCTAssertEqual(lists, 2, "one running pass and one queued pass make exactly two Worker lists")
        let started = await rig.fake.putStarted
        XCTAssertEqual(started, [nameA, nameB], "the queued pass sends the photo added to the ledger mid-push")
        let worker = await rig.fake.held
        XCTAssertEqual(worker[nameB], data("pho-b-1"), "the bytes that reached the Worker are pho-b-1's")
    }

    /// Refused calls do not each queue a pass: however many arrive, the running call makes one extra pass.
    /// A refused call applies no report, since apply(push:) runs only after a pass.
    func testManyRefusedCallsGiveOneExtraPass() async throws {
        let rig = try await makeRig(local: ["pho-a-1"])
        let ledger = try makeLedger(photos: ["pho-a-1"])
        let nameA = try await fname(rig, "pho-a-1")
        let hold = PhotoCallHold()
        await rig.fake.setHold(hold)
        await rig.fake.setPut(nameA, .hold)
        let run = PhotoRun()

        let first = Task { await run.run(push: rig.sync, ledger: ledger) }
        await hold.awaitEntry()
        for _ in 0..<3 { await run.run(push: rig.sync, ledger: ledger) }
        XCTAssertNil(run.message, "a refused call applies no report while the running pass is still held")
        hold.release()
        await first.value

        let lists = await rig.fake.listCalls
        XCTAssertEqual(lists, 2, "three refused calls still yield exactly one extra pass")
        let started = await rig.fake.putStarted
        XCTAssertEqual(started, [nameA], "the extra pass has nothing new to send")
    }

    /// A lone call makes one pass, and pushing is false once it returns.
    func testALoneCallMakesOnePassAndLeavesPushingFalse() async throws {
        let rig = try await makeRig(local: ["pho-a-1"])
        let ledger = try makeLedger(photos: ["pho-a-1"])
        let run = PhotoRun()

        await run.run(push: rig.sync, ledger: ledger)

        let lists = await rig.fake.listCalls
        XCTAssertEqual(lists, 1, "a lone call makes one pass, so one Worker list")
        XCTAssertFalse(run.pushing, "pushing is false once the call's loop ends")
    }

    /// pushing is true while a run is held in a put, and false again once the loop ends.
    func testPushingIsTrueWhileTheRunIsHeldInAPut() async throws {
        let rig = try await makeRig(local: ["pho-a-1"])
        let ledger = try makeLedger(photos: ["pho-a-1"])
        let nameA = try await fname(rig, "pho-a-1")
        let hold = PhotoCallHold()
        await rig.fake.setHold(hold)
        await rig.fake.setPut(nameA, .hold)
        let run = PhotoRun()

        let first = Task { await run.run(push: rig.sync, ledger: ledger) }
        await hold.awaitEntry()
        XCTAssertTrue(rig.sync.running, "anchor: the push is out, held in its put")
        XCTAssertTrue(run.pushing, "pushing is true while the run is held in a put")
        hold.release()
        await first.value

        XCTAssertFalse(run.pushing, "pushing is false once the loop ends")
    }

    /// apply(push:) runs after each pass, and the last pass's report is the one the run shows. Pass one names
    /// pho-gone-1 lost. Pass two finds it held on this device, so the last report names nothing lost.
    func testTheLastPassReportIsTheOneApplied() async throws {
        let rig = try await makeRig(local: ["pho-a-1"])
        let ledger = try makeLedger(photos: ["pho-a-1", "pho-gone-1"])
        let nameA = try await fname(rig, "pho-a-1")
        let hold = PhotoCallHold()
        await rig.fake.setHold(hold)
        await rig.fake.setPut(nameA, .hold)
        let run = PhotoRun()

        let first = Task { await run.run(push: rig.sync, ledger: ledger) }
        await hold.awaitEntry()
        await run.run(push: rig.sync, ledger: ledger)
        try await rig.store.put(id: "pho-gone-1", blob: PhotoBlob(data: data("pho-gone-1"), mime: "image/jpeg"))
        hold.release()
        await first.value

        let lists = await rig.fake.listCalls
        XCTAssertEqual(lists, 2, "anchor: the queued pass ran")
        XCTAssertEqual(run.lost, [], "the last pass found pho-gone-1 held here, so the last report names nothing lost")
    }

    /// A Stop during the running pass ends the call. The batch holds two photos, so the Stop is seen before the
    /// second one starts and the report is stopped. The stopped pass ends the loop, so the pass queued during it
    /// never runs: no second Worker list, and no put after the Stop. The stopped report shows no line but still
    /// names the photo its plan found lost.
    func testAStopMidPushEndsTheCallSoTheQueuedPassDoesNotRun() async throws {
        let rig = try await makeRig(local: ["pho-a-1", "pho-b-1", "pho-c-1"])
        let ledger = try makeLedger(photos: ["pho-a-1", "pho-c-1", "pho-gone-1"])
        let nameA = try await fname(rig, "pho-a-1")
        let hold = PhotoCallHold()
        await rig.fake.setHold(hold)
        await rig.fake.setPut(nameA, .hold)
        let run = PhotoRun()

        let first = Task { await run.run(push: rig.sync, ledger: ledger) }
        await hold.awaitEntry()
        await run.run(push: rig.sync, ledger: ledger)
        try ledger.commitPhoto("pho-b-1", toEnvelope: "env-1")
        XCTAssertTrue(rig.sync.running, "anchor: the Stop lands while the first pass is out")
        rig.sync.stop()
        hold.release()
        await first.value

        let lists = await rig.fake.listCalls
        XCTAssertEqual(lists, 1, "a Stop ends the call, so the queued pass never lists the Worker")
        let started = await rig.fake.putStarted
        XCTAssertEqual(started, [nameA], "a Stop starts no more puts, so pho-c-1 and the photo added mid-push are not sent")
        XCTAssertNil(run.message, "a stopped report shows no line")
        XCTAssertEqual(run.lost, ["pho-gone-1"], "the stopped pass still names the photo its plan found lost")
        XCTAssertFalse(run.pushing, "pushing is false once the call returns")
    }
}
