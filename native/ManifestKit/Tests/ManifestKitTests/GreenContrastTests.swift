// The received colour `green` is drawn as text on paper, greenSoft and card, so it clears the 4.5:1 floor on each
// (palette-tokens-contrast-floor). The measure is TokenContrast's, the one home of it. The audit cannot see a token
// (XCUITest reads no colour), so the floor is pinned here, on the token values in shared/tokens.json.

import Foundation
import XCTest
@testable import ManifestKit

final class GreenContrastTests: XCTestCase {
    func testGreenClearsTheFloorOnEachSurfaceItIsDrawnOn() throws {
        let palette = try Palette.decode(Data(contentsOf: PaletteTests.tokensURL))
        for surface in ["paper", "greenSoft", "card"] {
            let r = try TokenContrast.ratio("green", on: surface, palette)
            XCTAssertGreaterThanOrEqual(r, 4.5, "green on \(surface) is \(String(format: "%.2f", r)):1, under the 4.5:1 floor")
        }
    }
}
