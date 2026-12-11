// The words of the held box and the held chip (duo-card-in-hand; owner item 76 a, the held line holds a list of names with copies).
// They live in HeldName so these tests can read them: the screen draws these strings and writes no text of its own.
// The names are the normalized names HandModel holds. The text capitalises them as the screen does (localizedCapitalized).
// Stub signatures the builder lands first, on HeldName in ManifestKit/HandModel.swift:
//   static func boxLine(_ held: [HeldName]) -> String   // "" when nothing is held
//   static func chipText(_ held: [HeldName]) -> String  // "" when nothing is held; counts copies

import XCTest
@testable import ManifestKit

final class HandHeldTextTests: XCTestCase {
    /// One held name with one copy reads as the capitalised name alone, as the box did before it held a list.
    func testBoxLineOfOneCopyIsTheNameAlone() {
        XCTAssertEqual(HeldName.boxLine([HeldName(name: "lightning bolt", qty: 1)]), "Lightning Bolt",
                       "a single held copy is the capitalised name, with no count")
    }

    /// A count above one follows the name as ×N.
    func testBoxLineAddsTheCountAboveOne() {
        XCTAssertEqual(HeldName.boxLine([HeldName(name: "lightning bolt", qty: 2)]), "Lightning Bolt \u{00D7}2",
                       "two held copies of one name read as the name with ×2")
    }

    /// Several names read in the order they were held, joined by a middle dot. The count shows only where it is above one.
    func testBoxLineJoinsNamesInHeldOrder() {
        XCTAssertEqual(HeldName.boxLine([HeldName(name: "arcane signet", qty: 2), HeldName(name: "command tower", qty: 1)]),
                       "Arcane Signet \u{00D7}2 \u{00B7} Command Tower",
                       "the names read in the order they were held, joined by a middle dot")
    }

    /// A two-digit count is written in full, so the box never cuts it short.
    func testBoxLineCountsTwoDigitsInFull() {
        XCTAssertEqual(HeldName.boxLine([HeldName(name: "lightning bolt", qty: 12)]), "Lightning Bolt \u{00D7}12",
                       "a two-digit count is written in full")
    }

    /// An empty list has no box text, so the box is not drawn.
    func testBoxLineIsEmptyWhenNothingIsHeld() {
        XCTAssertEqual(HeldName.boxLine([]), "", "an empty list has no box text")
    }

    /// The chip counts copies, not names, so it matches the Post title's "N held".
    func testChipCountsCopiesNotNames() {
        XCTAssertEqual(HeldName.chipText([HeldName(name: "arcane signet", qty: 2), HeldName(name: "command tower", qty: 1)]), "3 held",
                       "two names with three copies in all read 3 held")
    }

    /// One held copy reads 1 held, as the chip did before.
    func testChipOfOneCopyReadsOneHeld() {
        XCTAssertEqual(HeldName.chipText([HeldName(name: "lightning bolt", qty: 1)]), "1 held",
                       "one held copy reads 1 held")
    }

    /// A two-digit count is written in full in the chip too.
    func testChipCountsTwoDigitsInFull() {
        XCTAssertEqual(HeldName.chipText([HeldName(name: "lightning bolt", qty: 12)]), "12 held",
                       "a two-digit count is written in full")
    }

    /// An empty list has no chip text, so the chip is not drawn.
    func testChipIsEmptyWhenNothingIsHeld() {
        XCTAssertEqual(HeldName.chipText([]), "", "an empty list has no chip text")
    }
}
