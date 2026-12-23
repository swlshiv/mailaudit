import SwiftUI
import UIKit
import ManifestKit

// Throwaway measuring probe. Commands come from <dir>/cmd ("seq verb rest"); state goes to <dir>/state.json.
@MainActor enum Probe {
    static var frames: [String: CGRect] = [:]
    static var info: [String: String] = [:]
    static var last = 0
    static var dir: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ProbeDir"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    static let command = Notification.Name("probe.command")
    static func r(_ f: CGRect) -> String { String(format: "x=%.1f y=%.1f w=%.1f h=%.1f maxY=%.1f", f.minX, f.minY, f.width, f.height, f.maxY) }
    static var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow)
    }
    static func start() {
        guard let dir else { return }
        for n in [UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardDidChangeFrameNotification, UIResponder.keyboardDidHideNotification, UIResponder.keyboardDidShowNotification] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { note in
                let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue
                let short = n.rawValue.replacingOccurrences(of: "UIKeyboard", with: "").replacingOccurrences(of: "Notification", with: "")
                MainActor.assumeIsolated {
                    guard let end else { return }
                    let w = Probe.window
                    let conv = w.map { $0.convert(end, from: $0.screen.coordinateSpace) }
                    Probe.info["kb.\(short)"] = "raw[\(Probe.r(end))] window[\(conv.map(Probe.r) ?? "?")]"
                }
            }
        }
        Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in MainActor.assumeIsolated { tick(dir) } }
    }
    static func tick(_ dir: String) {
        if let s = try? String(contentsOfFile: dir + "/cmd", encoding: .utf8) {
            let p = s.trimmingCharacters(in: .newlines).split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            if p.count >= 2, let seq = Int(p[0]), seq > last {
                last = seq
                NotificationCenter.default.post(name: command, object: nil, userInfo: ["verb": p[1], "arg": p.count > 2 ? p[2] : ""])
            }
        }
        var out = info
        out["ack"] = "\(last)"
        for (k, v) in frames { out["f.\(k)"] = r(v) }
        if let w = window {
            out["window.bounds"] = r(w.bounds)
            out["window.frameInScreen"] = r(w.convert(w.bounds, to: w.screen.coordinateSpace))
            out["screen.bounds"] = r(w.screen.bounds)
            out["screen.scale"] = "\(w.screen.scale)"
            let i = w.safeAreaInsets
            out["window.safeArea"] = "top=\(i.top) left=\(i.left) bottom=\(i.bottom) right=\(i.right)"
            out["orientation"] = "\(w.windowScene?.effectiveGeometry.interfaceOrientation.rawValue ?? -1)"
            out["sizeClass"] = "h=\(w.traitCollection.horizontalSizeClass.rawValue) v=\(w.traitCollection.verticalSizeClass.rawValue)"
            out["keyboardLayoutGuide"] = r(w.keyboardLayoutGuide.layoutFrame)
            var n = 0
            func walk(_ v: UIView) {
                if let t = v as? UITabBar {
                    out["tabbar\(n)"] = "\(r(t.convert(t.bounds, to: w))) hidden=\(t.isHidden) alpha=\(t.alpha)"
                    n += 1
                }
                v.subviews.forEach(walk)
            }
            walk(w)
        }
        if let d = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys, .prettyPrinted]) {
            try? d.write(to: URL(fileURLWithPath: dir + "/state.json"), options: .atomic)
        }
    }
}

extension View {
    func probe(_ name: String) -> some View {
        onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { Probe.frames[name] = $0 }
            .onDisappear { Probe.frames[name] = nil }
    }
    func onProbe(_ action: @escaping (String, String) -> Void) -> some View {
        onReceive(NotificationCenter.default.publisher(for: Probe.command)) {
            action($0.userInfo?["verb"] as? String ?? "", $0.userInfo?["arg"] as? String ?? "")
        }
    }
}

struct ProbeRoot: ViewModifier {
    @Environment(\.duoSpread) private var spread
    @Environment(\.duoHinge) private var hinge
    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { p in
                    Color.clear.onAppear { read(p) }
                        .onGeometryChange(for: String.self, of: { q in folds(q) }) { Probe.info["folds"] = $0 }
                        .onGeometryChange(for: String.self, of: { "\($0.size)" }) { Probe.info["root.size"] = $0 }
                }
                .ignoresSafeArea().allowsHitTesting(false)
            }
            .onChange(of: spread, initial: true) { _, s in Probe.info["spread"] = "\(s)" }
            .onChange(of: hinge, initial: true) { _, h in Probe.info["hinge"] = "\(h)" }
            .onAppear { if Probe.info["started"] == nil { Probe.info["started"] = "1"; Probe.start() } }
    }
    private func read(_ p: GeometryProxy) { Probe.info["folds"] = folds(p) }
    private nonisolated func folds(_ p: GeometryProxy) -> String {
        if #available(iOS 27.1, *) {
            let a = p.reservedRegions(kind: .division, options: .includeInactive).map { "\($0.frame)" }
            let b = p.reservedRegions(kind: .division).map { "\($0.frame)" }
            return "includeInactive=\(a) activeOnly=\(b)"
        }
        return "none"
    }
}
