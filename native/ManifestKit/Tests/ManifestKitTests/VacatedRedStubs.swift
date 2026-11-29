// RED STUBS for the vacated Undo notice. Delete this whole file when the builder adds the product members it
// stands in for. Each member returns a wrong value on purpose, so a case that uses it fails on an XCTAssert and
// not on a compile error (testing-throwing-assert-bad-kill).
//
// The builder deletes this file when it adds to ManifestKit:
//   - PackagesModel.VacatedUndo, vacatedUndo, lapsedUndos and dismissVacated(gk:) (Packages.swift)
//   - BulkNotice.line(count:seller:) (LedgerNotice.swift)

import Foundation
@testable import ManifestKit

/// RED STUBS for the Packages notice members. Delete with this file.
@MainActor
extension PackagesModel {
    /// RED STUB for the product value type. Same fields and labels, so a case compiles and fails on its value.
    struct VacatedUndo: Equatable, Sendable {
        let gk, seller: String
        let count, index: Int
        var line: String { "" }  // RED STUB: no line
    }
    var vacatedUndo: VacatedUndo? { nil }   // RED STUB: no notice is ever held
    var lapsedUndos: [VacatedUndo] { [] }   // RED STUB: no notice ever lapses
    func dismissVacated(gk: String) {}      // RED STUB: the notice stays
}

/// RED STUB for the Undo notice line. Delete with this file.
enum BulkNotice {
    static func line(count: Int, seller: String) -> String { "" }  // RED STUB: no line
}
