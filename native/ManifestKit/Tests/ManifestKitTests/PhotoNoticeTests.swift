// Photo notice tests (native-photo-screens-unwired, pull-warns-on-what-it-drops).
//
// The words the photo screens show, and when a lost photo is flagged. Each line is the web's text
// (src/app.jsx: PHOTO_SAYS, NO_PHOTO_BACKUP, LOST_PHOTO_SAYS, LOST_GRACE_MS, pushPhotos, pullPhotos).
// pushLine checks in the web's order: unreadable, then a Stop (silent), then an unknown list, then a
// failed upload, then "still to go", then a too-big photo. pullLine shows no line for an unreadable
// store, because pullPhotos sets only the unreadable flag. A pull names no photo as lost.
//
// Contract the tests name:
//   public enum PhotoNotice {
//       public static let lostSays: String
//       public static let graceMs: Double                 // 7 * 86400000
//       public static func showsLost(id: String, createdAt: Double, now: Double, lost: Set<String>, held: Bool) -> Bool
//       public static func pushLine(_ r: PhotoSyncReport) -> String?
//       public static func pullLine(_ r: PhotoSyncReport) -> String?
//   }
//   PhotoSyncReport.batch: Int                           // the size of the run's batch (PhotoSync sets it)

import Foundation
import XCTest
@testable import ManifestKit

final class PhotoNoticeTests: XCTestCase {
    typealias Kit = PhotoTestKit

    /// PHOTO_SAYS.server, the line for an unknown list, a failed upload, and a photo over the cap.
    private let backupLine = "Some photos are not backed up yet. They stay on this device and sync again on their own."
    /// PHOTO_SAYS.unreadable.
    private let deviceLine = "This device\u{2019}s photos could not be read, so no new photos were backed up."

    /// A run's report with the fields a test names. Every other field keeps its default, so a clean run is the default.
    private func report(known: Bool = true, unreadable: Bool = false, stopped: Bool = false, failed: Bool = false,
                        pushed: [String] = [], pulled: [String] = [], lost: [String] = [], tooBig: [String] = [],
                        left: Int = 0, batch: Int = 0) -> PhotoSyncReport {
        var r = PhotoSyncReport()
        r.known = known
        r.unreadable = unreadable
        r.stopped = stopped
        r.failed = failed
        r.pushed = pushed
        r.pulled = pulled
        r.lost = lost
        r.tooBig = tooBig
        r.left = left
        r.batch = batch
        return r
    }

    // MARK: lost photos

    func testTheLostLineIsTheWebsWords() {
        XCTAssertEqual(PhotoNotice.lostSays, "Photo lost: neither this device nor the backup has it.",
                       "LOST_PHOTO_SAYS in src/app.jsx")
    }

    func testTheGraceWindowIsSevenDaysInMilliseconds() {
        XCTAssertEqual(PhotoNotice.graceMs, 7 * 86_400_000, "LOST_GRACE_MS in src/app.jsx")
    }

    /// Exactly seven days is not past the grace. One millisecond more is.
    func testALostPhotoIsFlaggedOnlyPastTheGraceWindow() {
        let t0 = Kit.t0
        let grace = PhotoNotice.graceMs
        XCTAssertTrue(PhotoNotice.showsLost(id: "pho-a-1", createdAt: t0, now: t0 + grace + 1,
                                            lost: ["pho-a-1"], held: false),
                      "a lost photo one millisecond past the grace is flagged")
        XCTAssertFalse(PhotoNotice.showsLost(id: "pho-a-1", createdAt: t0, now: t0 + grace,
                                             lost: ["pho-a-1"], held: false),
                       "exactly seven days is not past the grace")
        XCTAssertFalse(PhotoNotice.showsLost(id: "pho-a-1", createdAt: t0, now: t0 + grace - 1,
                                             lost: ["pho-a-1"], held: false),
                       "inside the grace nothing is flagged")
    }

    /// The flag needs the photo in the lost set and not held here. Past grace alone is not enough.
    func testALostPhotoIsFlaggedOnlyWhenNoDeviceHoldsItAndItIsInTheLostSet() {
        let late = Kit.t0 + PhotoNotice.graceMs + 1
        XCTAssertTrue(PhotoNotice.showsLost(id: "pho-a-1", createdAt: Kit.t0, now: late,
                                            lost: ["pho-a-1"], held: false),
                      "a photo in the lost set and not held is flagged")
        XCTAssertFalse(PhotoNotice.showsLost(id: "pho-a-1", createdAt: Kit.t0, now: late,
                                             lost: ["pho-b-1"], held: false),
                       "a photo not in the lost set is not flagged")
        XCTAssertFalse(PhotoNotice.showsLost(id: "pho-a-1", createdAt: Kit.t0, now: late,
                                             lost: ["pho-a-1"], held: true),
                       "a photo this device holds is not flagged")
    }

    // MARK: push lines

    func testAnUnreadableStoreSaysThisDevicesPhotosCouldNotBeRead() {
        XCTAssertEqual(PhotoNotice.pushLine(report(unreadable: true)), deviceLine)
    }

    func testAnUnreadableStoreWinsOverAnUnknownList() {
        XCTAssertEqual(PhotoNotice.pushLine(report(known: false, unreadable: true)), deviceLine,
                       "the unreadable line is checked first, as in pushPhotos")
    }

    func testAnUnknownListSaysSomePhotosAreNotBackedUpYet() {
        XCTAssertEqual(PhotoNotice.pushLine(report(known: false)), backupLine)
    }

    /// With nothing sent the failure line has no prefix. With some sent it says how many of the batch went.
    func testAFailedUploadSaysHowManyOfTheBatchWentFirst() {
        XCTAssertEqual(PhotoNotice.pushLine(report(failed: true, batch: 3)), backupLine,
                       "a run that sent nothing has no prefix")
        XCTAssertEqual(PhotoNotice.pushLine(report(failed: true, pushed: ["pho-a-1", "pho-b-1"], batch: 5)),
                       "2 of 5 photos synced. " + backupLine,
                       "a run that sent two of five says so before the line")
    }

    func testATooBigPhotoSaysSomePhotosAreNotBackedUpYet() {
        XCTAssertEqual(PhotoNotice.pushLine(report(tooBig: ["pho-big-1"])), backupLine)
    }

    func testAPushWithPhotosLeftSaysHowManyAreStillToGo() {
        XCTAssertEqual(PhotoNotice.pushLine(report(pushed: ["pho-a-1", "pho-b-1"], left: 3)),
                       "2 photos sent \u{00B7} 3 still to go \u{2014} they send on the next sync.")
    }

    /// pushPhotos sets the still-to-go line after the too-big line, so it shows when both hold.
    func testStillToGoShowsOverATooBigPhoto() {
        XCTAssertEqual(PhotoNotice.pushLine(report(pushed: ["pho-a-1", "pho-b-1"], tooBig: ["pho-big-1"], left: 2)),
                       "2 photos sent \u{00B7} 2 still to go \u{2014} they send on the next sync.",
                       "the still-to-go line is the one the web shows last")
    }

    func testAStoppedPushSaysNothing() {
        XCTAssertEqual(PhotoNotice.pushLine(report(pushed: ["pho-a-1", "pho-b-1"], left: 2)),
                       "2 photos sent \u{00B7} 2 still to go \u{2014} they send on the next sync.",
                       "setup: the same run, not stopped, says how many are left")
        XCTAssertNil(PhotoNotice.pushLine(report(stopped: true, pushed: ["pho-a-1", "pho-b-1"], left: 2)),
                     "a Stop is silent, as the web is when its sync generation moves on")
    }

    func testACleanPushSaysNothing() {
        XCTAssertEqual(PhotoNotice.pushLine(report(pushed: ["pho-a-1"], left: 1)),
                       "1 photos sent \u{00B7} 1 still to go \u{2014} they send on the next sync.",
                       "setup: a run with one left says so")
        XCTAssertNil(PhotoNotice.pushLine(report(pushed: ["pho-a-1", "pho-b-1"], batch: 2)),
                     "a run that sent all it had says nothing")
    }

    // MARK: pull lines

    func testAPullWithPhotosLeftSaysHowManyWillArrive() {
        XCTAssertEqual(PhotoNotice.pullLine(report(pulled: ["pho-a-1"], left: 2)),
                       "2 more will arrive on the next sync.")
    }

    /// pullPhotos reports an unknown plan with the same line as a push.
    func testAPullThatCannotSeeTheListSaysSomePhotosAreNotBackedUpYet() {
        XCTAssertEqual(PhotoNotice.pullLine(report(known: false)), backupLine)
    }

    /// pullPhotos sets the unreadable flag and shows no line. A Stop and a clean pull show none either.
    func testAPullOnAnUnreadableStoreStoppedOrCleanSaysNothing() {
        XCTAssertEqual(PhotoNotice.pullLine(report(pulled: ["pho-a-1"], left: 2)),
                       "2 more will arrive on the next sync.", "setup: a pull with two left says so")
        XCTAssertNil(PhotoNotice.pullLine(report(unreadable: true)),
                     "an unreadable store shows no pull line, as pullPhotos does")
        XCTAssertNil(PhotoNotice.pullLine(report(stopped: true, pulled: ["pho-a-1"], left: 2)),
                     "a Stop is silent")
        XCTAssertNil(PhotoNotice.pullLine(report(pulled: ["pho-a-1", "pho-b-1"])),
                     "a clean pull is silent")
    }
}
