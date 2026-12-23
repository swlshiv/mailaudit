// Package card paint, on screen (lane N15, native-build-lanes, card-the-bar-is-out-of-flow,
// no-layout-shift-under-pointer, order-id-button-stops-propagate). The strings and the tokens are
// pinned in ManifestKit (PackageCard*Tests); these cases pin what only the screen can show: the
// link is there and big enough, the bar's fact is spoken while check-ins move nothing, and the pill
// on screen reads the model's text.
//
// Red-first. The builder makes these pass. The tests read no colour: XCUITest cannot.
//
// Contract the tests name, besides the identifiers of PackagesShellUITests:
//   order-link:<gk>   one per package, an XCUIElement of type link whose label holds the order id and
//                     "TCGplayer". At least 44pt each way, and inside its package row. A tap on it
//                     must not check anything in or close the card. One case taps it and brings the app back.
//   card-date:<gk>    the header's date line. Its label holds the whole line, the lost-mail warning included.
//   bulk-clear:<gk>   Clear Check-ins (PackageBulkUITests holds the rest of its contract). There only while a copy
//                     is in. Its value is "N of M copies in", the fact the card's progress bar draws. The bar
//                     itself is hidden from the accessibility tree (the audit flagged the 3pt bar), so the
//                     cases here read the fact from this value; PackagesModel.bars still pins when the bar shows.
//   card-pill:<gk>    the "N left · $X" pill; its label is the pill text. Absent when nothing is owed.
//   got-qty:<line key> the mono got/qty read-out of a line with more than one copy. Its label or its
//                     value reads "got/qty", as the web stepper prints it. Absent on a one-copy line.
//   step-minus:<line key>, step-plus:<line key>  the − and + buttons under a multi-copy line's detail line.
//                     Each tap moves the count by one, never below 0 or above the line's qty.
//   card-slot:<gk>    the reserved frame that holds the pill or the RECEIVED stamp. It keeps its frame
//                     through the check-in that completes a package. Its value is the pill's text, or
//                     "Received" once nothing is owed.
// Seed by name: -ManifestUITestSeed <file in shared/fixtures>. The hook must take the name; the bundled
// ledger.json is the default. The long-seller case names ledger-long-seller.json.
// Launch arguments are the shell tests': -ManifestUITestSeed, -ManifestUITestWidth.
//
// Every key here is fake. The tests read no Keychain item.

import ManifestKit
import XCTest

@MainActor
final class PackageCardUITests: XCTestCase {
    static let package = "A1::Alpha Cards"
    // Lightning Bolt 1 copy, Counterspell 1 copy, Brainstorm 2 copies: a tap checks a line's full quantity,
    // so the three taps leave 1, 2 and then all 4 of the 4 copies in.
    static let lines = ["A1|0|pLightningBolt", "A1|1|pCounterspell", "A1|2|pBrainstorm"]
    static let minHit: CGFloat = 44

    // MARK: helpers

    /// `seed` names a fixture file to seed from; nil seeds the bundled ledger, as every other case does.
    func launch(seed: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed"] + (seed.map { [$0] } ?? []) + ["-ManifestUITestWidth", "375"]
        app.launch()
        app.tabBars.buttons["Packages"].tap()
        return app
    }

    func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Every package row, check-in control and order link, by identifier.
    func frames(_ app: XCUIApplication) -> [String: CGRect] {
        var out: [String: CGRect] = [:]
        for prefix in ["package-row:", "checkin:", "order-link:"] {
            let found = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).allElementsBoundByIndex
            for el in found { out[el.identifier] = el.frame }
        }
        return out
    }

    func wait(_ predicate: String, for el: XCUIElement, _ message: String) {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: el)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: 5), .completed, message)
    }

    // MARK: the order link

    /// Every package has a link to TCGplayer: a real link element, named for its order, 44pt each way, in its card.
    /// The Packages list is lazy, so a card far down is not in the tree until the list has scrolled near it. The row ids
    /// are collected across the scroll, then each card and its link are mounted before they are read.
    func testEveryPackageHasAnOrderLinkInsideItsCard() throws {
        let app = launch()
        XCTAssertTrue(element(app, "package-row:\(Self.package)").waitForExistence(timeout: 5), "the Packages rows did not load")
        var gks = Set<String>()
        func collectRows() {
            let rows = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "package-row:")).allElementsBoundByIndex
            for row in rows { gks.insert(String(row.identifier.dropFirst("package-row:".count))) }
        }
        collectRows()
        for _ in 0..<5 {
            let seen = gks.count
            app.swipeUp()
            collectRows()
            if gks.count == seen { break }
        }
        XCTAssertGreaterThanOrEqual(gks.count, 4, "the fixture holds four packages")
        for gk in gks.sorted() {
            XCTAssertTrue(ScreenKit.mount(app, "package-row:\(gk)"), "no card for \(gk) on the list")
            XCTAssertTrue(ScreenKit.mount(app, "order-link:\(gk)"), "no order link for \(gk)")
            let row = element(app, "package-row:\(gk)")
            let link = element(app, "order-link:\(gk)")
            let orderId = String(gk.split(separator: ":", maxSplits: 1).first ?? "")
            XCTAssertEqual(link.elementType, .link, "the order id for \(gk) must be a link element")
            XCTAssertTrue(link.label.contains(orderId) && link.label.contains("TCGplayer"),
                          "the link label \(link.label.debugDescription) should name order \(orderId) and TCGplayer")
            XCTAssertGreaterThanOrEqual(link.frame.width, Self.minHit, "the link for \(gk) is narrower than 44pt")
            XCTAssertGreaterThanOrEqual(link.frame.height, Self.minHit, "the link for \(gk) is shorter than 44pt")
            XCTAssertTrue(row.frame.insetBy(dx: -1, dy: -1).contains(link.frame), "the link for \(gk) lies outside its card")
        }
    }

    // MARK: the bar, the pill and the layout through a package's three taps

    /// Checking the lines of A1 in one by one: nothing moves, not the link, not any row, not the tapped
    /// control; Clear speaks the bar's fact after each tap ("1 of 4", "2 of 4", "4 of 4 copies in", the bar itself
    /// being out of the accessibility tree); the pill reads the model's text and goes with the last copy. The A1 card is scrolled fully into view first:
    /// below the fold, the first tap would scroll the list and every frame would move. The at-rest checks come
    /// after that scroll, so they also prove the scroll checked nothing in.
    func testCheckInsMoveNothingWhileTheBarComesAndGoes() throws {
        let app = launch()
        ScreenKit.showEverything(app)  // Unreceived would drop the card once its last line is checked in
        let gk = Self.package
        let clear = element(app, "bulk-clear:\(gk)"), pill = element(app, "card-pill:\(gk)")
        let row = element(app, "package-row:\(gk)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the A1 row is missing")
        app.reveal(row, whole: true)

        XCTAssertFalse(clear.exists, "nothing is in yet: Clear is not there, and no \"copies in\" fact is spoken")
        XCTAssertEqual(pill.label, "4 left \u{00B7} $4.00", "the pill at rest")
        var previous = frames(app)
        XCTAssertNotNil(previous["order-link:\(gk)"], "the order link is missing, so the shift check below would skip it")

        let pills = ["3 left \u{00B7} $3.00", "2 left \u{00B7} $1.00"]  // Lightning in, then Counterspell in
        let copiesIn = [1, 2, 4]  // after each tap: Lightning 1, Counterspell 1, Brainstorm 2
        for (i, key) in Self.lines.enumerated() {
            let control = element(app, "checkin:\(key)")
            XCTAssertTrue(control.waitForExistence(timeout: 5), "the check-in control \(key) is missing")
            control.tap()
            wait("label BEGINSWITH 'Undo check in'", for: control, "the check-in of \(key) did not land")

            let now = frames(app)
            for (id, frame) in previous {
                XCTAssertEqual(now[id], frame, "\(id) moved when \(key) was checked in")
            }
            previous = now

            XCTAssertTrue(clear.waitForExistence(timeout: 3), "a copy is in after \(key): Clear must be there to speak the fact")
            let fact = "\(copiesIn[i]) of 4 copies in"
            wait("value == '\(fact)'", for: clear, "Clear's value did not become \(fact) after \(key)")
            XCTAssertEqual(clear.value as? String, fact, "Clear's value after \(key): the progress bar's fact")
            if i < 2 {
                XCTAssertEqual(pill.label, pills[i], "the pill after \(key)")
            } else {
                wait("exists == false", for: pill, "every copy is in: no pill")
            }
        }
    }

    // MARK: the got/qty read-out

    /// The mono got/qty read-out shows on a line with more than one copy, as the web stepper prints it.
    /// Brainstorm (qty 2) reads 0/2 at rest and 2/2 once checked in. Lightning Bolt and Counterspell
    /// (qty 1) have no read-out. The shared fixture holds no qty-3 line, so the 1/3 form is not here.
    func testMultiCopyLinesShowGotOverQtyAndSingleCopyLinesShowNone() throws {
        let app = launch()
        let brainstorm = "A1|2|pBrainstorm"
        XCTAssertTrue(element(app, "package-row:\(Self.package)").waitForExistence(timeout: 5), "the A1 row is missing")

        /// The read-out's label and value, or no entries when the line has no read-out.
        func readout(_ key: String) -> [String] {
            let el = element(app, "got-qty:\(key)")
            guard el.exists else { return [] }
            return [el.label, (el.value as? String) ?? ""]
        }

        XCTAssertTrue(readout(brainstorm).contains("0/2"), "Brainstorm has 2 copies: its read-out reads 0/2 at rest, got \(readout(brainstorm))")
        let control = element(app, "checkin:\(brainstorm)")
        XCTAssertTrue(control.waitForExistence(timeout: 5), "the check-in control for Brainstorm is missing")
        control.tap()
        wait("label BEGINSWITH 'Undo check in'", for: control, "the Brainstorm check-in did not land")
        XCTAssertTrue(readout(brainstorm).contains("2/2"), "both copies in: the read-out reads 2/2, got \(readout(brainstorm))")

        for key in ["A1|0|pLightningBolt", "A1|1|pCounterspell"] {
            XCTAssertEqual(readout(key), [], "\(key) has one copy and shows no read-out")
        }
    }

    // MARK: a long seller on a one-line card

    static let longSeller = "Fictional Mega Cards Emporium and Trading Post of the Northern Realm Holdings Limited Incorporated"
    static let longSellerSeed = "ledger-long-seller.json"
    static let longSellerPackage = "L1::\(longSeller)"
    static let longSellerLine = "L1|0|pTestCard"

    /// A seller name far wider than the card. Its label stays one line inside the card, and the pill slot
    /// keeps its frame when the package's only copy is checked in. Showing is Everything, so the card stays listed through that
    /// check-in; under Unreceived it would drop, and the slot with it (Showing: Unreceived drops a completed card).
    func testLongSellerStaysOneLineInsideTheCardAndTheSlotKeepsItsFrame() throws {
        let app = launch(seed: Self.longSellerSeed)
        ScreenKit.showEverything(app)
        let row = element(app, "package-row:\(Self.longSellerPackage)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the long-seller row is missing: the seed did not load \(Self.longSellerSeed)")
        guard row.exists else { return }

        let seller = row.descendants(matching: .any).matching(NSPredicate(format: "label == %@", Self.longSeller)).firstMatch
        let name = row.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Test Card")).firstMatch
        let slot = element(app, "card-slot:\(Self.longSellerPackage)")
        XCTAssertTrue(seller.exists, "the seller label is missing from the card")
        XCTAssertTrue(name.exists, "the one-line reference label, the item name, is missing")
        XCTAssertTrue(slot.exists, "the pill slot card-slot:\(Self.longSellerPackage) is missing")
        guard seller.exists, name.exists, slot.exists else { return }

        // One line: the seller label is under 1.5 one-line item-name labels tall. A wrap is about two.
        XCTAssertLessThan(seller.frame.height, 1.5 * name.frame.height,
                          "the seller wraps: \(seller.frame.height)pt against a one-line \(name.frame.height)pt")
        // Inside the card: the seller ends before the pill slot and inside the row.
        XCTAssertLessThanOrEqual(seller.frame.maxX, slot.frame.minX, "the seller runs under the pill slot")
        XCTAssertLessThanOrEqual(seller.frame.maxX, row.frame.maxX, "the seller runs past the card's edge")

        // The slot keeps its frame through the check-in that completes the package.
        let before = slot.frame
        let control = element(app, "checkin:\(Self.longSellerLine)")
        XCTAssertTrue(control.waitForExistence(timeout: 5), "the check-in control for the long-seller line is missing")
        control.tap()
        wait("label BEGINSWITH 'Undo check in'", for: control, "the check-in of the long-seller line did not land")
        XCTAssertEqual(element(app, "card-slot:\(Self.longSellerPackage)").frame, before,
                       "the pill slot moved when the only copy was checked in")
    }

    // MARK: the stepper on a multi-copy line

    /// A line with more than one copy has the web's − and + stepper under its detail line. Brainstorm (×2)
    /// reads 0/2 at rest. + takes it to 1/2 and − takes it back to 0/2. The detail line sits above the stepper.
    func testMultiCopyLineHasAStepperUnderItsDetail() throws {
        let app = launch()
        let brainstorm = "A1|2|pBrainstorm"
        let row = element(app, "package-row:\(Self.package)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the A1 row is missing")

        let readout = element(app, "got-qty:\(brainstorm)")
        XCTAssertEqual(readout.label, "0/2", "Brainstorm reads 0/2 at rest")
        let minus = element(app, "step-minus:\(brainstorm)")
        let plus = element(app, "step-plus:\(brainstorm)")
        XCTAssertTrue(minus.waitForExistence(timeout: 3), "no − button on the Brainstorm ×2 line")
        XCTAssertTrue(plus.waitForExistence(timeout: 3), "no + button on the Brainstorm ×2 line")
        guard minus.exists, plus.exists else { return }
        XCTAssertEqual(minus.elementType, .button, "− must be a button")
        XCTAssertEqual(plus.elementType, .button, "+ must be a button")

        // The detail reads "×2 · Test Set · Near Mint": the fixture's set and condition, no finish.
        let detail = row.descendants(matching: .staticText)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "×2 ·")).firstMatch
        XCTAssertTrue(detail.exists, "the detail line of Brainstorm ×2 is missing")
        guard detail.exists else { return }
        XCTAssertLessThanOrEqual(detail.frame.maxY, minus.frame.minY,
                                 "the detail line ends at \(detail.frame.maxY)pt, below the stepper's top at \(minus.frame.minY)pt")

        plus.tap()
        wait("label == '1/2'", for: readout, "+ did not raise Brainstorm to 1/2")
        minus.tap()
        wait("label == '0/2'", for: readout, "− did not lower Brainstorm back to 0/2")

        // A tap on the row's empty space, right of the detail text, checks the whole line in, and again takes it out.
        app.reveal(row, whole: true)
        let blank = CGPoint(x: detail.frame.maxX + 40, y: detail.frame.midY)
        XCTAssertLessThan(blank.x, row.frame.maxX - 12, "the point right of the detail text is off the row")
        ScreenKit.tap(app, at: blank)
        wait("label == '2/2'", for: readout, "a tap on the row's empty space did not check Brainstorm in")
        ScreenKit.tap(app, at: blank)
        wait("label == '0/2'", for: readout, "a second tap on the row's empty space did not take Brainstorm out")

        // The stepper's area takes no row tap, as the web wrapper stops it. Each step after a tap there would read
        // otherwise had that tap checked the line in or out.
        ScreenKit.tap(app, at: CGPoint(x: readout.frame.midX, y: readout.frame.midY))
        plus.tap()
        wait("label == '1/2'", for: readout, "a tap on the got/qty figure toggled the line: + after it did not read 1/2")
        ScreenKit.tap(app, at: CGPoint(x: (minus.frame.maxX + readout.frame.minX) / 2, y: minus.frame.midY))
        minus.tap()
        wait("label == '0/2'", for: readout, "a tap between − and the figure toggled the line: − after it did not read 0/2")
        ScreenKit.tap(app, at: CGPoint(x: plus.frame.maxX + 30, y: plus.frame.midY))
        plus.tap()
        wait("label == '1/2'", for: readout, "a tap right of + in the stepper's row toggled the line: + after it did not read 1/2")
    }

    // MARK: the whole row

    /// As the web's ItemRow, a tap on a row's title, detail or empty space checks the line in or out, once. The box
    /// keeps toggling once.
    func testATapAnywhereOnAOneCopyRowTogglesItOnce() throws {
        let app = launch()
        ScreenKit.showEverything(app)  // Unreceived would drop the card's checked lines
        let row = element(app, "package-row:\(Self.package)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the A1 row is missing")
        app.reveal(row, whole: true)
        let key = Self.lines[0]
        let box = element(app, "checkin:\(key)")
        XCTAssertTrue(box.waitForExistence(timeout: 5), "the Lightning Bolt box is missing")
        XCTAssertTrue(box.label.hasPrefix("Check in"), "Lightning Bolt did not start unchecked")

        // The title is the "Lightning Bolt" text level with the box: the card's header may name the item too.
        let titles = row.descendants(matching: .staticText).matching(NSPredicate(format: "label == %@", "Lightning Bolt"))
            .allElementsBoundByIndex.filter { $0.frame.midY > box.frame.minY && $0.frame.midY < box.frame.maxY }
        let title = try XCTUnwrap(titles.first, "no Lightning Bolt title sits level with its box")
        ScreenKit.tap(app, at: CGPoint(x: title.frame.midX, y: title.frame.midY))
        wait("label BEGINSWITH 'Undo check in'", for: box, "a tap on the title did not check the line in")

        let detail = element(app, PackageCard.detailID(key: key, state: .done))
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "the checked line has no detail text")
        let detailFrame = detail.frame
        ScreenKit.tap(app, at: CGPoint(x: detailFrame.midX, y: detailFrame.midY))
        wait("label BEGINSWITH 'Check in'", for: box, "a tap on the detail line did not take the line out")

        let blank = CGPoint(x: detailFrame.maxX + 40, y: detailFrame.midY)
        XCTAssertLessThan(blank.x, row.frame.maxX - 12, "the point right of the detail text is off the row")
        ScreenKit.tap(app, at: blank)
        wait("label BEGINSWITH 'Undo check in'", for: box, "a tap on the row's empty space did not check the line in")

        // A box tap that also reached the row would toggle twice. The cards figure is read after each tap.
        let other = element(app, "checkin:\(Self.lines[1])")
        let cards = element(app, "tally-cards")
        other.tap()
        wait("value == '2/14'", for: cards, "a tap on the Counterspell box did not count its card in")
        XCTAssertTrue(box.label.hasPrefix("Undo check in"), "Lightning Bolt did not stay checked in")
        other.tap()
        wait("value == '1/14'", for: cards, "a second tap on the Counterspell box did not count its card out")
        XCTAssertTrue(other.label.hasPrefix("Check in"), "the Counterspell box did not toggle back once")
    }

    // MARK: the space under a card's last line

    /// The web row pads 12pt at the top and at the bottom. A one-line card keeps at least 10pt between its
    /// last text and its bottom edge. D1 (Urza's Saga) is the one-line card in the shared fixture.
    func testOneLineCardKeepsTenPointsBelowItsLastText() throws {
        let app = launch()
        let row = element(app, "package-row:D1::Delta Cards")
        // D1 sits below the fold on the lazy list, so mount scrolls it near before its text is read.
        XCTAssertTrue(ScreenKit.mount(app, "package-row:D1::Delta Cards"), "the one-line D1 card is missing")
        guard let last = row.descendants(matching: .staticText).allElementsBoundByIndex
            .max(by: { $0.frame.maxY < $1.frame.maxY }) else {
            XCTFail("the D1 card holds no text")
            return
        }
        let space = row.frame.maxY - last.frame.maxY
        XCTAssertGreaterThanOrEqual(space, 10,
                                    "the last text \(last.label.debugDescription) sits \(space)pt above the card's bottom edge; the web row keeps 12pt")
    }

    // MARK: the order status value

    /// The "Order status" slot carries the pill's text as its value, and "Received" once nothing is owed.
    /// A VoiceOver reader hears the status the card shows.
    func testOrderStatusSlotValueIsThePillTextThenReceived() throws {
        let app = launch()
        ScreenKit.showEverything(app)  // Unreceived would drop the card once its last line is checked in
        let gk = Self.package
        let slot = element(app, "card-slot:\(gk)")
        let pill = element(app, "card-pill:\(gk)")
        XCTAssertTrue(slot.waitForExistence(timeout: 5), "the A1 status slot is missing")
        XCTAssertEqual(pill.label, "4 left \u{00B7} $4.00", "the pill at rest")
        XCTAssertEqual(slot.value as? String, pill.label, "the status slot's value must be the pill's text")

        for key in Self.lines {
            // The check-in control is a Button (ItemLine.swift): a typed query, not the whole-tree walk, which timed out on the runner.
            let control = app.descendants(matching: .button).matching(identifier: "checkin:\(key)").firstMatch
            XCTAssertTrue(control.waitForExistence(timeout: 15), "the check-in control \(key) is missing")
            control.tap()
            wait("label BEGINSWITH 'Undo check in'", for: control, "the check-in of \(key) did not land")
        }
        wait("exists == false", for: pill, "every copy is in: no pill")
        XCTAssertEqual(slot.value as? String, "Received", "a done package's status value must be Received")
    }

    // MARK: open and closed (src/app.jsx PackageCard)

    /// The seller text of a card's header, the part of it that only toggles.
    func header(_ app: XCUIApplication, _ gk: String = PackageCardUITests.package) -> XCUIElement {
        element(app, "package-row:\(gk)").staticTexts[String(gk.split(separator: ":").last ?? "")].firstMatch
    }

    /// An owed card starts open. A header tap closes it and another opens it, and the header stays where it was. A long press
    /// on the selectable seller and a tap on Stamp do their own work and leave the card open.
    func testAHeaderTapClosesAndOpensACard() {
        let app = launch(seed: ScreenKit.oneOrderSeed)
        let gk = Self.package
        let line = element(app, "checkin:\(Self.lines[0])")
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a card with copies owed does not start open")
        let link = element(app, "order-link:\(gk)"), slot = element(app, "card-slot:\(gk)")
        let linkFrame = link.frame, slotFrame = slot.frame

        header(app).tap()

        wait("exists == false", for: line, "a tap on the header did not close the card")
        XCTAssertFalse(element(app, "bulk-row:\(gk)").exists, "a closed card keeps its bulk row")
        XCTAssertFalse(element(app, "stamp-button:\(gk)").exists, "a closed card keeps its Stamp control")
        XCTAssertEqual(link.frame, linkFrame, "the order link moved when the card closed")
        XCTAssertEqual(slot.frame, slotFrame, "the status slot moved when the card closed")

        header(app).tap()
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a second tap on the header did not open the card")

        header(app).press(forDuration: 1.2)
        XCTAssertTrue(line.exists, "a touch and hold on the seller closed the card")

        ScreenKit.tap(app, "stamp-button:\(gk)", .button)
        XCTAssertTrue(element(app, "stamp-editor:\(gk)").waitForExistence(timeout: 5), "Stamp did not open its editor")
        XCTAssertTrue(line.exists, "the Stamp control closed the card")

        ScreenKit.tap(app, "order-link:\(gk)", .link)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 20) || app.state != .runningForeground, "the order link did not leave the app")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "the app did not come back")
        XCTAssertTrue(line.waitForExistence(timeout: 5), "the order link closed the card")
    }

    /// The card the user completes stays open under them, also after a scroll away and back. Made again on the next view
    /// change, it starts closed, and a header tap opens it.
    func testACompletedCardStaysOpenUntilTheViewComesBackClosed() {
        let app = launch()
        ScreenKit.showEverything(app)  // Unreceived would drop the card once Mark all completes it
        let gk = Self.package, id = "package-row:\(Self.package)"
        XCTAssertTrue(ScreenKit.mount(app, id), "the A1 row is missing")
        ScreenKit.tap(app, "bulk-mark:\(gk)", .button)
        wait("value == 'Received'", for: element(app, "card-slot:\(gk)"), "Mark all did not complete the card")
        let line = element(app, "checkin:\(Self.lines[0])")
        XCTAssertTrue(line.exists, "completing the card closed it under the user")

        for _ in 0..<4 { app.swipeUp() }
        for _ in 0..<4 { app.swipeDown() }
        XCTAssertTrue(ScreenKit.mount(app, id), "the A1 row is missing after the scroll")
        XCTAssertTrue(ScreenKit.mount(app, "checkin:\(Self.lines[0])"), "the completed card closed during a scroll away and back")

        app.tabBars.buttons["Tally"].tap()
        app.tabBars.buttons["Packages"].tap()

        XCTAssertTrue(ScreenKit.mount(app, id), "the A1 row is missing after the tab change")
        wait("exists == false", for: line, "a card with every copy in does not start closed")
        app.reveal(element(app, id), whole: true)
        header(app).tap()
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a header tap did not open the completed card")
    }

    // MARK: the date line

    /// A1 is untracked and ordered 2026-07-01, so it is past 30 days on any run day: the tier asserted here does not age.
    /// Completing the card takes the flag away, and the date line keeps its height, so nothing under it moves.
    func testTheDateLineKeepsItsHeightWhenTheLostFlagGoes() {
        let app = launch(seed: ScreenKit.oneOrderSeed)
        ScreenKit.showEverything(app)
        let gk = Self.package
        let row = element(app, "package-row:\(gk)")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the A1 row is missing")
        let flag = row.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "refund window closing")).firstMatch
        XCTAssertTrue(flag.waitForExistence(timeout: 5), "an untracked order over 30 days old shows no refund-window warning")
        guard flag.exists else { return }
        let date = element(app, "card-date:\(gk)")
        XCTAssertTrue(date.label.contains("untracked"), "the date line does not say untracked: \(date.label)")
        let height = date.frame.height
        let link = element(app, "order-link:\(gk)")
        let drop = link.frame.minY - row.frame.minY

        ScreenKit.tap(app, "bulk-mark:\(gk)", .button)

        wait("exists == false", for: flag, "a done package keeps its warning")
        XCTAssertEqual(date.frame.height, height, "the date line changed height when the warning went")
        XCTAssertEqual(link.frame.minY - row.frame.minY, drop, "the order link moved when the warning went")
    }
}
