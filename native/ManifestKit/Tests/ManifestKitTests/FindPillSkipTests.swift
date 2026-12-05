// The Find pill's audit skip (owner ruling 95 b, 2026-11-21 19:54 CST, audit-skips-measured-flags). isUnderFindPill
// decides whether the contrast audit skips a finding under the pill. FindPillID holds the three identifiers the view
// sets and the skip reads, so the two cannot drift apart.
//
// Skipped (true): a contrast finding whose element frame shares area with the pill's frame, with or without an identifier.
// Kept (false): a finding that is not contrast, a finding with no element, no pill, an empty or null frame on either side,
// an element that only touches the pill's edge, and the pill's own field and clear control.
//
// Frames are plain numbers. Fake fixtures only.

import CoreGraphics
import XCTest
@testable import ManifestKit

final class FindPillSkipTests: XCTestCase {
    /// The pill: 335 pt wide, 48 pt tall, from y 720 to y 768.
    static let pill = CGRect(x: 20, y: 720, width: 335, height: 48)
    /// An element inside the pill.
    static let inside = CGRect(x: 20, y: 740, width: 100, height: 20)

    func underPill(contrast: Bool = true, identifier: String? = "stamp-button:C1",
                   element: CGRect? = FindPillSkipTests.inside, pill: CGRect? = FindPillSkipTests.pill) -> Bool {
        isUnderFindPill(contrast: contrast, identifier: identifier, element: element, pill: pill)
    }

    func testContrastThatOverlapsThePillIsSkipped() {
        XCTAssertTrue(underPill(), "contrast inside the pill")
        XCTAssertTrue(underPill(element: CGRect(x: 20, y: 700, width: 100, height: 40)), "contrast across the pill's top edge")
        XCTAssertTrue(underPill(element: CGRect(x: 20, y: 750, width: 100, height: 40)), "contrast across the pill's bottom edge")
        XCTAssertTrue(underPill(element: CGRect(x: 20, y: 700, width: 100, height: 200)), "contrast on an element that spans the whole pill")
        XCTAssertTrue(underPill(identifier: nil), "contrast on an element with no identifier")
    }

    func testARowFrameThatOverlapsThePillIsSkipped() {
        let row = CGRect(x: 0, y: 640, width: 375, height: 100)
        XCTAssertTrue(underPill(identifier: "package-row:D1::Delta Cards", element: row), "a Packages row whose frame overlaps the pill")
    }

    func testEveryOtherAuditTypeIsKept() {
        XCTAssertFalse(underPill(contrast: false), "a non-contrast finding under the pill")
    }

    func testAnElementThatOnlyTouchesThePillIsKept() {
        XCTAssertFalse(underPill(element: CGRect(x: 20, y: 700, width: 100, height: 20)), "contrast that ends on the pill's top edge")
        XCTAssertFalse(underPill(element: CGRect(x: 20, y: 768, width: 100, height: 20)), "contrast that starts on the pill's bottom edge")
    }

    func testAFindingWithNoElementOrNoPillIsKept() {
        XCTAssertFalse(underPill(element: nil), "a finding with no element")
        XCTAssertFalse(underPill(pill: nil), "no pill is drawn")
    }

    func testAnEmptyFrameOnEitherSideIsKept() {
        XCTAssertFalse(underPill(element: CGRect(x: 20, y: 740, width: 0, height: 20)), "an element with an empty frame")
        XCTAssertFalse(underPill(pill: .zero), "a pill frame that is empty")
        XCTAssertFalse(underPill(pill: .null), "a null pill frame")
    }

    func testThePillsOwnFieldAndClearControlAreKept() {
        XCTAssertFalse(underPill(identifier: FindPillID.field, element: CGRect(x: 20, y: 740, width: 300, height: 40)),
                       "contrast on the pill's field")
        XCTAssertFalse(underPill(identifier: FindPillID.clear, element: CGRect(x: 300, y: 740, width: 44, height: 44)),
                       "contrast on the pill's clear control")
    }

    func testTheIdentifiersAreTheOnesTheViewSets() {
        XCTAssertEqual(FindPillID.pill, "find-pill")
        XCTAssertEqual(FindPillID.field, "find-field")
        XCTAssertEqual(FindPillID.clear, "find-clear")
    }
}
