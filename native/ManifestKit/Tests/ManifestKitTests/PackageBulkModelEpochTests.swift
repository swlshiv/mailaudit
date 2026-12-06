// The held Undo's epoch (PackagesModel.undoEpoch, moved by dropHeld). Every ending of the held Undo moves it, so a Mark all
// that is still awaiting its Undo count cannot set the Undo over a write that ended it while the count was awaited.
// The cases extend PackageBulkModelTests, so they share its rig and its bulking helper. Fake fixtures only.

import Foundation
import XCTest
@testable import ManifestKit

extension PackageBulkModelTests {
    /// The press's count is awaited after its writes and before its Undo is set. This runs Mark all on A1 as a task, yields
    /// until its counts land (the press is then suspended on its Undo count, and has not set the Undo yet), and runs `write`
    /// in the same main-actor turn. The ledger is Unreceived, so a completed card leaves the list when the list is re-read.
    /// The press finishes before this returns. The staging is the one of testAHandCheckInWhileMarkAllAwaitsItsUndoCountEndsTheUndo.
    private func markAllWithAWriteDuringItsUndoCount(_ write: @MainActor (PackagesModel) async throws -> Void) async throws -> PackagesModel {
        let (model, _) = try await rig(received: [:], unreceived: true)
        let press = Task { try await bulking(model).bulk(gk: Self.gk, on: true) }
        var looks = 0
        while model.received[Self.a2] != 2 {
            looks += 1
            guard looks < 1_000_000 else {
                XCTFail("the press never wrote its counts, so the write had no window")
                return model
            }
            await Task.yield()
        }
        XCTAssertNil(model.bulkUndoGk, "scope: the press has written its counts but has not set its Undo yet")
        XCTAssertTrue(model.rows.contains { $0.gk == Self.gk }, "scope: A1 is still listed while the press awaits its count")

        try await write(model)
        try await press.value
        return model
    }

    /// The epoch the model holds, read through its Mirror: it is private, and no public value shows it.
    private func epoch(_ model: PackagesModel, file: StaticString = #filePath, line: UInt = #line) throws -> Int {
        try XCTUnwrap(peek(model, "undoEpoch") as Int?, "PackagesModel has no undoEpoch, the counter dropHeld moves", file: file, line: line)
    }

    /// A check-in on another card lands while Mark all awaits its count. The check-in ends the Undo, and its re-read hides
    /// the completed A1. The press must then hold no Undo, and no notice may stand for one.
    func testEpochHoldWriteThatHidesTheCardHoldsNoUndo() async throws {
        let model = try await markAllWithAWriteDuringItsUndoCount { model in try await model.checkIn(key: Self.e1, count: 1) }

        XCTAssertFalse(model.rows.contains { $0.gk == Self.gk }, "anchor: the write's re-read hides the completed card under Unreceived")
        XCTAssertNil(model.bulkUndoGk, "the write ended the Undo, so the press must not hold one over it")
        XCTAssertNil(model.vacatedUndo, "no notice stands for an Undo that the write ended")
        XCTAssertEqual(model.lapsedUndos.map(\.gk), [], "the write left no lapsed notice behind, since no Undo was held when it landed")
    }

    /// endBulkUndo (a tab change, a restore or a Reset) lands while Mark all awaits its count. The press must hold no Undo.
    func testEpochHoldEndBulkUndoDuringTheCountHoldsNoUndo() async throws {
        let model = try await markAllWithAWriteDuringItsUndoCount { model in model.endBulkUndo() }

        XCTAssertNil(model.bulkUndoGk, "endBulkUndo ended the Undo, so the press must not hold one over it")
        XCTAssertNil(model.vacatedUndo, "no notice stands for an Undo that endBulkUndo ended")
    }

    /// Control for the two cases above: with nothing landing in the window, the same staging holds A1's Undo and shows its
    /// notice, since A1 is off the list under Unreceived. Green on the code and on a dropHeld without the epoch move.
    func testEpochHoldControlNothingLandsStillHoldsTheUndo() async throws {
        let model = try await markAllWithAWriteDuringItsUndoCount { _ in }

        XCTAssertEqual(model.bulkUndoGk, Self.gk, "with nothing landing, the press holds its Undo")
        XCTAssertEqual(model.vacatedUndo, PackagesModel.VacatedUndo(gk: Self.gk, seller: "Seller A", count: 3, index: 0),
                       "the held Undo's notice sits at A1's place and counts its three copies")
    }

    /// dismissVacated of the held card ends the held Undo through dropHeld, so it moves the epoch once.
    func testEpochDismissVacatedOfTheHeldCardMovesTheEpoch() async throws {
        let (model, _) = try await rig(received: [:], unreceived: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        XCTAssertEqual(model.bulkUndoGk, Self.eGk, "anchor: E1's Mark all holds its Undo")
        let before = try epoch(model)

        model.dismissVacated(gk: Self.eGk)

        XCTAssertNil(model.bulkUndoGk, "dismissVacated of the held card ends the held Undo")
        XCTAssertEqual(try epoch(model), before + 1, "dismissVacated of the held card ends the Undo through dropHeld, which moves the epoch once")
    }

    /// Control: dismissVacated of a lapsed card, not the held one, ends only that notice. It does not end the held Undo, and
    /// it moves no epoch, since no held Undo ends. Green on the code and on a dropHeld without the epoch move.
    func testEpochDismissVacatedOfALapsedCardLeavesTheEpoch() async throws {
        let (model, _) = try await rig(received: [:], unreceived: true)
        try await bulking(model).bulk(gk: Self.eGk, on: true)
        try await bulking(model).bulk(gk: Self.fGk, on: true)
        XCTAssertEqual(model.lapsedUndos.map(\.gk), [Self.eGk], "anchor: E1's Undo lapsed when F1's Mark all landed")
        XCTAssertEqual(model.bulkUndoGk, Self.fGk, "anchor: F1 holds the Undo")
        let before = try epoch(model)

        model.dismissVacated(gk: Self.eGk)

        XCTAssertEqual(model.lapsedUndos.map(\.gk), [], "dismissVacated ends the lapsed notice of E1")
        XCTAssertEqual(model.bulkUndoGk, Self.fGk, "dismissVacated of a lapsed card leaves the held Undo alone")
        XCTAssertEqual(try epoch(model), before, "dismissVacated of a lapsed card ends no held Undo, so the epoch does not move")
    }
}
