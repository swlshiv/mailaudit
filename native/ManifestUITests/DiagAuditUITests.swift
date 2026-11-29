// Scratch diagnostic, never committed to the PR: runs the audit in controlled states and writes what it judged.
import ObjectiveC
import XCTest

@MainActor
final class DiagAuditUITests: XCTestCase {
    static let out = "/private/tmp/claude-501/-Users-shivinate-Developer-mailaudit--claude-worktrees-contrast-flag-cause-375c44/0523bd0b-7838-441b-8fd8-667e5088fe86/scratchpad/diag-out/"

    func probe(_ name: String, tab: String, seed: String? = nil, extra: [String] = [], runs: Int = 4, settle: TimeInterval = 0) throws {
        let app = XCUIApplication()
        var args = ["-ManifestUITestSeed"]
        if let seed { args.append(seed) }
        args += ["-ManifestUITestWidth", "375"] + extra
        app.launchArguments = args
        app.launch()
        app.tabBars.buttons[tab].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "masthead").firstMatch.waitForExistence(timeout: 10))
        if settle > 0 { Thread.sleep(forTimeInterval: settle) }
        for i in 0..<runs {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: Self.out + "\(name)-\(i)-before.png"))
            var lines: [String] = []
            let t0 = Date()
            try app.performAccessibilityAudit { issue in
                let e = issue.element
                let f = e?.frame
                lines.append("\(issue.compactDescription) ||| \(issue.detailedDescription.replacingOccurrences(of: "\n", with: " ")) ||| id=\(e?.identifier ?? "nil") label=\(e?.label ?? "nil") frame=\(f.map { "\($0.minX),\($0.minY),\($0.width),\($0.height)" } ?? "nil")")
                if e == nil { lines.append("PRIVATE " + Self.ivars(issue, depth: 0)) }
                return true
            }
            let secs = Date().timeIntervalSince(t0)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: Self.out + "\(name)-\(i)-after.png"))
            let head = "DIAG \(name) run \(i) secs \(secs) issues \(lines.count)"
            try ([head] + lines).joined(separator: "\n").write(toFile: Self.out + "\(name)-\(i).txt", atomically: true, encoding: .utf8)
            print(head); lines.forEach { print("DIAG " + $0) }
        }
        try app.debugDescription.write(toFile: Self.out + "\(name)-tree.txt", atomically: true, encoding: .utf8)
    }

    /// Every object ivar of the issue, and of the AXAudit objects inside it, for the finding with no element.
    static func ivars(_ o: AnyObject, depth: Int) -> String {
        var out = "<\(type(of: o))"
        var cls: AnyClass? = object_getClass(o)
        while let c = cls, c != NSObject.self {
            var n: UInt32 = 0
            if let list = class_copyIvarList(c, &n) {
                for i in 0..<Int(n) {
                    let iv = list[i]
                    let name = ivar_getName(iv).map { String(cString: $0) } ?? "?"
                    let enc = ivar_getTypeEncoding(iv).map { String(cString: $0) } ?? "?"
                    if enc.hasPrefix("@"), let v = object_getIvar(o, iv) as AnyObject? {
                        let t = String(describing: type(of: v))
                        if depth < 2, t.contains("Audit") || t.contains("Accessibility") { out += " \(name)=\(ivars(v, depth: depth + 1))" } else { out += " \(name)=\(String(describing: v).prefix(300))" }
                    } else {
                        let base = Unmanaged.passUnretained(o).toOpaque() + ivar_getOffset(iv)
                        if enc.hasPrefix("{CGRect") { out += " \(name)=\(base.assumingMemoryBound(to: CGRect.self).pointee)" }
                        else if enc == "q" || enc == "Q" { out += " \(name)=\(base.assumingMemoryBound(to: Int.self).pointee)" }
                        else { out += " \(name):\(enc)" }
                    }
                }
                free(list)
            }
            cls = class_getSuperclass(c)
        }
        return out + ">"
    }

    func testVariants() throws {
        for v in ["base", "noop", "clip", "opaque"] { try probe("var-\(v)", tab: "Tally", extra: ["-DiagVariant", v], runs: 3) }
    }

    /// Which audit type moves the screen: each type alone on one fresh launch, contrast first.
    func testPasses() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ManifestUITestSeed", "-ManifestUITestWidth", "375"]
        app.launch()
        app.tabBars.buttons["Tally"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "masthead").firstMatch.waitForExistence(timeout: 10))
        let field = app.descendants(matching: .any).matching(identifier: "tally-search").firstMatch
        let order: [(String, XCUIAccessibilityAuditType)] = [("contrast", .contrast), ("elementDetection", .elementDetection), ("hitRegion", .hitRegion),
            ("description", .sufficientElementDescription), ("trait", .trait), ("contrast-again", .contrast), ("textClipped", .textClipped), ("contrast-after-clipped", .contrast),
            ("dynamicType", .dynamicType), ("contrast-after-dynamic", .contrast)]
        var report: [String] = []
        for (name, type) in order {
            let before = field.frame
            var lines: [String] = []
            try app.performAccessibilityAudit(for: type) { i in
                lines.append("\(i.compactDescription) id=\(i.element?.identifier ?? "nil") label=\(i.element?.label ?? "nil") frame=\(i.element.map { "\($0.frame)" } ?? "nil")")
                return true
            }
            report.append("PASS \(name) field \(before) -> \(field.frame) issues \(lines.count)")
            report += lines
        }
        try report.joined(separator: "\n").write(toFile: Self.out + "passes.txt", atomically: true, encoding: .utf8)
    }

    func testTallyFull() throws { try probe("tally-full", tab: "Tally") }
    func testTallySettled() throws { try probe("tally-settled", tab: "Tally", settle: 6) }
    func testPackages() throws { try probe("packages", tab: "Packages") }
    func testOrphaned() throws { try probe("orphaned", tab: "Orphaned", runs: 3) }
}
