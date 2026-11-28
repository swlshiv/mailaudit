// Red only. Never committed to duo-find-tests: it stubs the Packages query and the Find pill skip, so the Kit cases compile
// on the old commit and each case fails on its own assert. The builder's real symbols replace these. Delete this file when
// they land (the stubs would shadow them).

import CoreGraphics
import Foundation
import ManifestKit

extension PackagesModel {
    /// Stub: the query is never kept.
    var query: String { "" }

    /// Stub: a query changes nothing, so the rows stay as they were.
    func setQuery(_ text: String) async throws {}
}

/// Stub with the identifiers the view will set, so the id cases pass and only the skip cases are red.
enum FindPillID {
    static let pill = "find-pill"
    static let field = "find-field"
    static let clear = "find-clear"
}

/// Stub: the skip never fires.
func isUnderFindPill(contrast: Bool, identifier: String?, element: CGRect?, pill: CGRect?) -> Bool { false }
