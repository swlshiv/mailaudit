import ManifestKit
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The one advisory line on the working screens (ruled-head-one-advisory-entrance). It shows what SyncLine.code
/// names, and a tap opens the Ledger tab with the Sync panel open. Its value is that code,
/// so a test does not depend on the wording. Manila with manilaInk text, a rule above and a rule below, never red:
/// an unbacked-up ledger is a state to fix (ControlPaint's advisory parts, LedgerPaint's rule).
struct SyncAdvisoryLine: View {
    let sync: SyncClient
    let open: () -> Void

    @Environment(\.syncPanelOpen) private var panelOpen
    @Environment(\.photosUnreadable) private var photosUnreadable
    /// What the line holds while it is on screen, so that it changes only when no press is in progress
    /// (no-layout-shift-under-pointer). Read only while `onScreen`: a line that appears shows the current state at once.
    @State private var held: Shown?
    @State private var onScreen = false

    private struct Shown: Equatable { let code, text: String }

    private var current: Shown? {
        guard let code = sync.lineCode(panelOpen: panelOpen, photosUnreadable: photosUnreadable),
              let text = SyncLine.text(for: code, lastSyncAt: sync.lastSyncAt) else { return nil }
        return Shown(code: code, text: text)
    }

    var body: some View {
        let current = current
        // A stack, so the task has a view to live on while there is no line.
        VStack(spacing: 0) {
            if let shown = onScreen ? held : current { line(shown) }
        }
        .task(id: current) {
            if onScreen { await sync.pressGate?.waitClear() }
            guard !Task.isCancelled else { return }
            held = current
            onScreen = true
        }
        .onDisappear { onScreen = false }
    }

    private func line(_ shown: Shown) -> some View {
        Button(action: open) {
            Text(shown.text)
                .font(.cochin(13.5, relativeTo: .footnote)).lineSpacing(3)
                .foregroundStyle(paint(.advisoryText))
                .multilineTextAlignment(.leading)
                .padding(8)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                // A background ignores the safe area by default and would paint under the status bar.
                .background(paint(.advisoryFill), ignoresSafeAreaEdges: [])
                .overlay(alignment: .top) { rule }
                .overlay(alignment: .bottom) { rule }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shown.text)
        .accessibilityValue(shown.code)
        .accessibilityIdentifier("sync-advisory")
        .padding(.horizontal, 16)  // the web's column gutter, outside the element so its frame is the fill
        .padding(.bottom, 16)  // the web's marginBottom
    }

    private var rule: some View {
        Rectangle().fill(LedgerPaint.token(.advisoryRule, armed: false).map(Parchment.color) ?? .clear).frame(height: 1)
    }
}

extension EnvironmentValues {
    /// The Ledger tab's Sync panel is open, on whichever tab is shown.
    @Entry var syncPanelOpen = false
    /// The last photo run could not read this device's photos (PhotoRun.unreadable).
    @Entry var photosUnreadable = false
}

/// Tells the press gate when a finger is down and when it is up, anywhere in the window. It watches
/// and never decides: it recognizes nothing, cancels no touch and delays none. A scroll takes the touch
/// from the views and ends the press like a lift (auto-apply-happens-now).
struct PressWatcher: UIViewRepresentable {
    let gate: PressGate?

    func makeUIView(context: Context) -> WatcherView { WatcherView() }
    func updateUIView(_ view: WatcherView, context: Context) { view.recognizer.gate = gate }

    final class WatcherView: UIView {
        let recognizer = PressRecognizer()
        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }
    }

    final class PressRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
        @MainActor var gate: PressGate?

        init() {
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesBegan = false
            delaysTouchesEnded = false
            delegate = self
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { MainActor.assumeIsolated { gate?.down() } }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { lifted(event) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { lifted(event) }

        /// The press ends when the last finger is up or cancelled.
        private func lifted(_ event: UIEvent) {
            guard event.allTouches?.allSatisfy({ $0.phase == .ended || $0.phase == .cancelled }) ?? true else { return }
            MainActor.assumeIsolated { gate?.up() }
            state = .failed
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
