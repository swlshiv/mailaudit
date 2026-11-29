// RED STUBS for the Showing and refocus slice. Delete this whole file when the builder lands the
// product types it stands in for. Each member below returns a wrong value on purpose, so a case that
// uses it fails on an XCTAssert and not on a compile error (testing-throwing-assert-bad-kill).
//
// The builder deletes this file when it adds:
//   - ViewOptions (ManifestKit/ViewOptions.swift): the class and every member of it stubbed here.
//   - PackagesModel: init(engine:store:options:), hideReceived, setHideReceived(_:), viewOpened(),
//     emptyLine, refocusRequest.
//   - TallyModel: init(engine:store:options:).
// A leftover stub shadows the product type and returns wrong values, so the cases go red, not green.

import Foundation
@testable import ManifestKit

/// RED STUB for the product ViewOptions. Delete with this file.
@MainActor
final class ViewOptions {
    var hideDone = false                 // RED STUB: the product default is true (Unreceived)
    var refocusAfterCheckIn = false      // RED STUB: the product default is true when the key is missing
    init(defaults: UserDefaults = .standard) {}
    func leftForeground(in store: LedgerStore) {}                                  // RED STUB: no clock is kept
    func returnedToForeground(in store: LedgerStore, engine: RulesEngine) async throws -> Bool { false }  // RED STUB
}

/// RED STUBS for the Packages members the base lacks. Delete with this file.
@MainActor
extension PackagesModel {
    /// RED STUB: the options are ignored.
    convenience init(engine: RulesEngine, store: LedgerStore, options: ViewOptions) { self.init(engine: engine, store: store) }
    var hideReceived: Bool { false }                     // RED STUB: the product default is true
    func setHideReceived(_ on: Bool) async throws {}     // RED STUB: Showing does not move
    func viewOpened() async throws {}                    // RED STUB: sticky lines do not end
    var emptyLine: String? { "" }                        // RED STUB: no empty text
    var refocusRequest: Int { 0 }                        // RED STUB: never moves
}

/// RED STUB for the Tally init that takes the shared options. Delete with this file.
@MainActor
extension TallyModel {
    /// RED STUB: the options are ignored.
    convenience init(engine: RulesEngine, store: LedgerStore, options: ViewOptions) { self.init(engine: engine, store: store) }
}
