import CoreGraphics
import XCTest
@testable import ManifestKit

// Duo spread rules (lane duo-spread-kit; decision duo-card-in-hand; measurement duo-fold-and-keyboard).
// The open iPhone Duo's inner screen splits at the fold: two pages side by side, or stacked when the fold is horizontal.
//
// API this file pins. The builder adds it in native/ManifestKit/Sources/ManifestKit/DuoSpread.swift.
//   public enum DuoHinge: Equatable, Sendable { case none, closed, halfOpen, flat }
//   extension DuoHinge {
//       public init<Status: Equatable>(status: Status?, closed: Status, partiallyOpen: Status, fullyOpen: Status)  // nil or unknown: .none
//   }
//   public enum DuoSpread: Equatable, Sendable {
//       case single
//       case sideBySide(left: CGRect, right: CGRect)   // a fold taller than wide
//       case stacked(top: CGRect, bottom: CGRect)      // a fold wider than tall
//       public static func layout(window: CGSize, folds: [CGRect], hinge: DuoHinge) -> DuoSpread
//       public var pageRects: (left: CGRect, right: CGRect)? { get }   // nil on one page
//       public func stackedPages(keyboardTop: CGFloat?) -> (top: CGRect, bottom: CGRect)?
//           // nil unless stacked. keyboardTop is the keys' reported top, nil with the keys down. The keys draw 44 pt higher,
//           // so the bottom page keeps 180 pt above that drawn top; the fold keeps its height
//       public static func spreads(tab: DuoTab) -> Bool
//       public func pageRects(for tab: DuoTab) -> (left: CGRect, right: CGRect)?
//           // the tab's two pages: side by side for the spreading tabs; stacked for .cardInHand only; nil on one page
//   }
//   public enum DuoTab: Equatable, Sendable { case ledger, tally, orphaned, cardInHand, packages }  // the enum may hold more cases
//     .packages is the Packages tab as it is today (lane duo-tabs-spread): one page, the web's layout. It is not .cardInHand.
//   public enum DuoTabBar {
//       public static func frame(in spread: DuoSpread, height: CGFloat) -> CGRect?
//   }
//
// pageRects: the answer page is always `right`. Side by side it is the right page. Stacked, it is the top page,
// so `left` is the bottom page.
// Rects are in window points, origin top-left.

final class DuoSpreadTests: XCTestCase {
    // The open inner screen is 951 x 669 pt. The fold, 40 pt wide at 455.5 to 495.5 pt, comes from one reading
    // (measurement duo-fold-and-keyboard). It is not fixed: the build re-reads it.
    private let window = CGSize(width: 951, height: 669)
    private let fold = CGRect(x: 455.5, y: 0, width: 40, height: 669)
    private let leftPage = CGRect(x: 0, y: 0, width: 455.5, height: 669)
    private let rightPage = CGRect(x: 495.5, y: 0, width: 455.5, height: 669)

    // Held tall, the same screen is 669 x 951 pt, and its fold runs across it at 455.5 to 495.5 pt.
    private let heldTall = CGSize(width: 669, height: 951)
    private let heldTallFold = CGRect(x: 0, y: 455.5, width: 669, height: 40)

    func testFortyPointFoldGivesTwoPages() throws {
        for hinge in [DuoHinge.halfOpen, .flat] {
            XCTAssertEqual(DuoSpread.layout(window: window, folds: [fold], hinge: hinge),
                           .sideBySide(left: leftPage, right: rightPage),
                           "\(hinge): a 40 pt fold splits 951 pt into two 455.5 pt pages")
        }
        let rects = try XCTUnwrap(DuoSpread.layout(window: window, folds: [fold], hinge: .halfOpen).pageRects)
        XCTAssertEqual(rects.right, rightPage, "the answer page is second when side by side")
    }

    func testClosedIsSingle() {
        XCTAssertEqual(DuoSpread.layout(window: window, folds: [fold], hinge: .closed), .single,
                       "a closed device shows the outer screen as one page")
    }

    func testNoHingeWithFoldIsSingle() {
        XCTAssertEqual(DuoSpread.layout(window: window, folds: [fold], hinge: DuoHinge.none), .single,
                       "a device with no hinge stays one page, even with a fold inside the window")
    }

    func testHingeStatusMapping() {
        // Int statuses stand in for the SDK's struct: 0 closed, 1 partially open, 2 fully open, 99 unknown.
        func hinge(_ status: Int?) -> DuoHinge {
            DuoHinge(status: status, closed: 0, partiallyOpen: 1, fullyOpen: 2)
        }
        XCTAssertEqual(hinge(0), DuoHinge.closed)
        XCTAssertEqual(hinge(1), DuoHinge.halfOpen)
        XCTAssertEqual(hinge(2), DuoHinge.flat)
        XCTAssertEqual(hinge(nil), DuoHinge.none, "no status gives no hinge")
        XCTAssertEqual(hinge(99), DuoHinge.none, "an unknown status is not flat, so it never splits the screen")
    }

    func testFoldAtEdgeIsSingle() {
        // A fold that reaches an edge leaves one page empty, so it does not split the screen.
        let cases: [(size: CGSize, fold: CGRect)] = [
            (window, CGRect(x: 0, y: 0, width: 40, height: 669)),      // left edge
            (window, CGRect(x: 911, y: 0, width: 40, height: 669)),    // right edge
            (heldTall, CGRect(x: 0, y: 0, width: 669, height: 40)),    // top edge
            (heldTall, CGRect(x: 0, y: 911, width: 669, height: 40)),  // bottom edge
        ]
        for (size, edge) in cases {
            XCTAssertEqual(DuoSpread.layout(window: size, folds: [edge], hinge: .halfOpen), .single,
                           "a fold at the edge, \(edge), gives one page")
        }
    }

    func testStackedPutsAnswerOnTop() throws {
        let spread = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)
        let top = CGRect(x: 0, y: 0, width: 669, height: 455.5)
        let bottom = CGRect(x: 0, y: 495.5, width: 669, height: 455.5)

        XCTAssertEqual(spread, .stacked(top: top, bottom: bottom), "held tall, the fold stacks the pages")
        let rects = try XCTUnwrap(spread.pageRects)
        XCTAssertEqual(rects.right, top, "the answer page is always right, and stacked it is the top page")
        XCTAssertEqual(rects.left, bottom, "stacked, the other page is left, below the answer")
    }

    func testBarUnderRightPage() {
        let spread = DuoSpread.layout(window: window, folds: [fold], hinge: .halfOpen)

        XCTAssertEqual(DuoTabBar.frame(in: spread, height: 50), CGRect(x: 495.5, y: 619, width: 455.5, height: 50),
                       "two pages side by side put the tab bar under the right page")
    }

    func testBarNilWhenStacked() {
        let stacked = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)

        XCTAssertNil(DuoTabBar.frame(in: stacked, height: 50), "stacked pages keep the system bar")
        XCTAssertNil(DuoTabBar.frame(in: .single, height: 50), "one page keeps the system bar")
    }

    func testLedgerFullWidth() {
        XCTAssertFalse(DuoSpread.spreads(tab: .ledger), "the Ledger tab stays full width on the open Duo")
        for tab in [DuoTab.tally, .orphaned, .cardInHand] {
            XCTAssertTrue(DuoSpread.spreads(tab: tab), "\(tab) spreads over both pages")
        }
    }

    // Decision duo-card-in-hand, Defaults: "Packages does not spread on the open Duo. It keeps the web's one-page layout."
    // .cardInHand spreads (the test above) and is not built yet, so the Packages tab needs its own case. Mapping it to
    // .cardInHand would spread Packages. Red until the builder adds .packages, as a missing member fails the build.
    // When Card in Hand lands as the open Duo's Packages tab, that lane re-points this test (outcomes-tests-are-statements).
    func testPackagesFullWidth() {
        XCTAssertFalse(DuoSpread.spreads(tab: .packages), "the Packages tab keeps one page on the open Duo until Card in Hand is built")
    }

    // Card in Hand is the one tab that spreads on a stacked spread too (decision duo-card-in-hand, round 2 item 28 a).
    // pageRects(for:) is the one home of a tab's two pages: side by side for the spreading tabs, stacked for .cardInHand
    // only, and nil on one page. The answer page is right; stacked, it is the top page (testStackedPutsAnswerOnTop).
    // The builder lands it first as a stub with the old behaviour, which gives nil for a stacked Card in Hand. These run
    // red there (an XCTUnwrap, a named cause), and the green controls beside them pass on that stub.
    func testCardInHandPagesWhenStacked() throws {
        let stacked = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)
        let rects = try XCTUnwrap(stacked.pageRects(for: .cardInHand), "Card in Hand has two pages when stacked")
        XCTAssertEqual(rects.right, CGRect(x: 0, y: 0, width: 669, height: 455.5), "the answer page is right, and stacked it is the top page")
        XCTAssertEqual(rects.left, CGRect(x: 0, y: 495.5, width: 669, height: 455.5), "stacked, the query page is left, below the answer")
    }

    func testOtherTabsStayOnePageWhenStacked() {
        let stacked = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)
        for tab in [DuoTab.tally, .orphaned, .packages, .ledger] {
            XCTAssertNil(stacked.pageRects(for: tab), "\(tab) stays one page when stacked")
        }
    }

    func testCardInHandPagesSideBySide() throws {
        let spread = DuoSpread.layout(window: window, folds: [fold], hinge: .halfOpen)
        let rects = try XCTUnwrap(spread.pageRects(for: .cardInHand), "Card in Hand has two pages side by side")
        XCTAssertEqual(rects.left, leftPage, "the query page is left, side by side")
        XCTAssertEqual(rects.right, rightPage, "the answer page is right, side by side")
        XCTAssertEqual(spread.pageRects(for: .tally)?.right, rightPage, "Tally spreads side by side")
        XCTAssertNil(spread.pageRects(for: .packages), "Packages keeps one page side by side")
    }

    func testNoCardInHandPagesOnOnePage() {
        XCTAssertNil(DuoSpread.single.pageRects(for: .cardInHand), "one page has no pages for Card in Hand")
        let closed = DuoSpread.layout(window: window, folds: [fold], hinge: .closed)
        XCTAssertNil(closed.pageRects(for: .cardInHand), "a closed device has no pages for Card in Hand")
    }

    // The keys' reported top is in window points, and the keys draw 44 pt higher (DuoHandUITests.keyboardDrawnAbove,
    // measurement duo-fold-and-keyboard). With the keys up, the bottom page keeps 180 pt above that drawn top. Where it
    // has less, its top moves up, the fold keeps its 40 pt height, and the top page ends at the fold's new top. The
    // window's bottom edge stays put.
    func testStackedPagesKeysDownKeepsPages() throws {
        let spread = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)
        let pages = try XCTUnwrap(spread.stackedPages(keyboardTop: nil), "a stacked spread gives its two pages with the keys down")
        XCTAssertEqual(pages.top, CGRect(x: 0, y: 0, width: 669, height: 455.5), "keys down, the top page is the layout's")
        XCTAssertEqual(pages.bottom, CGRect(x: 0, y: 495.5, width: 669, height: 455.5), "keys down, the bottom page is the layout's")
    }

    // Keys reported at 688 (951 less the 263 pt keyboard height) draw their top at 644. The bottom page has 644 - 495.5 =
    // 148.5 pt there, under 180, so its top moves to 644 - 180 = 464. The fold runs 424 to 464, so the top page is 0 to 424.
    func testStackedPagesKeysUpMoveBottomPageUp() throws {
        let spread = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)
        XCTAssertEqual(spread, .stacked(top: CGRect(x: 0, y: 0, width: 669, height: 455.5),
                                       bottom: CGRect(x: 0, y: 495.5, width: 669, height: 455.5)),
                       "held tall, the fold stacks the pages before the keys move them")
        let pages = try XCTUnwrap(spread.stackedPages(keyboardTop: 688), "keys up over a stacked spread still give two pages")
        XCTAssertEqual(pages.bottom, CGRect(x: 0, y: 464, width: 669, height: 487),
                       "keys at 688 draw their top at 644, so the bottom page's top moves up to 180 pt above it, at 464")
        XCTAssertEqual(pages.top, CGRect(x: 0, y: 0, width: 669, height: 424),
                       "the top page ends at the fold's new top, 424, 40 pt above the bottom page")
    }

    // Keys reported at 760 draw their top at 716. The bottom page has 716 - 495.5 = 220.5 pt there, more than 180, so nothing moves.
    func testStackedPagesKeysLowChangesNothing() throws {
        let spread = DuoSpread.layout(window: heldTall, folds: [heldTallFold], hinge: .halfOpen)
        let pages = try XCTUnwrap(spread.stackedPages(keyboardTop: 760), "keys low over a stacked spread still give two pages")
        XCTAssertEqual(pages.top, CGRect(x: 0, y: 0, width: 669, height: 455.5), "keys leaving 180 pt, the top page is the layout's")
        XCTAssertEqual(pages.bottom, CGRect(x: 0, y: 495.5, width: 669, height: 455.5), "keys leaving 180 pt, the bottom page is the layout's")
    }

    func testStackedPagesNilWhenNotStacked() {
        let sideBySide = DuoSpread.layout(window: window, folds: [fold], hinge: .halfOpen)
        XCTAssertNil(DuoSpread.single.stackedPages(keyboardTop: 688), "one page has no stacked pages, keys up")
        XCTAssertNil(sideBySide.stackedPages(keyboardTop: 688), "side by side has no stacked pages, keys up")
        XCTAssertNil(sideBySide.stackedPages(keyboardTop: nil), "side by side has no stacked pages, keys down")
    }
}
