import ManifestKit
import SwiftUI

/// The floating search pill of the Packages tab (src/app.jsx `.mdl-pill`; phone-nav-is-bottom-bar, Find). The text
/// follows `query` and reports each change. A clear button shows while the field holds text (owner item 46, answer a,
/// 2026-11-08 10:55 CST; departs from the web's `.mdl-pill`, whose input has none). It sets the text to "", as the empty
/// list's Clear search does. Its 44 x 44 slot is laid out while the field is empty too, as a clear spacer, so the field
/// never changes width as the first character lands (no-layout-shift-under-pointer).
///
/// At normal text sizes the field holds two lines at rest (`lineLimit(2...3)`). The second line is for the hit region: a
/// vertical-axis field's hit region is its text view, not its frame, and the accessibility audit calls a one-line one
/// smaller than 44pt. Two Cochin lines clear it. At accessibility sizes one line is already taller than 44pt, so the field
/// holds one line, and an empty second line would only hide list rows behind a taller pill. The whole pill takes a tap and
/// focuses the field. The Return key submits: a vertical-axis field types a newline, which is read as the submit.
struct FindPill: View {
    let query: String
    let change: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool
    /// The field's selection. nil before each change of `text` made here, so no index into the old text is left behind.
    @State private var selection: TextSelection?
    @Environment(\.findRefocus) private var refocus
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The web's words at normal sizes. At accessibility sizes the sentence is cut, because a placeholder does not wrap in a
    /// vertical-axis field, so the short word keeps every letter.
    private var promptText: String { typeSize.isAccessibilitySize ? "Find" : "Find card, set, seller, order" }

    /// Two lines at rest for the 44pt hit region; one at accessibility sizes, where a single line is already taller than 44pt.
    private var fieldLines: ClosedRange<Int> { typeSize.isAccessibilitySize ? 1...1 : 2...3 }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 20)).foregroundStyle(Parchment.inkSoft)
                .accessibilityHidden(true)
            TextField("Search", text: Binding(get: { text }, set: { v in
                if v.contains("\n") { selection = nil; text = v.replacingOccurrences(of: "\n", with: ""); focused = false } else { text = v }
            }), selection: $selection, prompt: Text(promptText).foregroundStyle(Parchment.inkSoft), axis: .vertical)
                .lineLimit(fieldLines).textFieldStyle(.plain).focused($focused).submitLabel(.search)
                .font(.cochin(16, relativeTo: .body)).foregroundStyle(Parchment.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier(FindPillID.field)
            clearSlot
        }
        .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: FindPillMetrics.height)
        // Opaque paper, no material: list text under a translucent pill shows through and fails the contrast audit.
        .background(Capsule().fill(Parchment.paper))
        .overlay(Capsule().strokeBorder(focused ? Parchment.accent : Parchment.line, lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture { focused = true }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(FindPillID.pill)
        .onAppear { text = query }
        .onChange(of: query) { _, new in if new != text { selection = nil; text = new } }
        .onChange(of: text) { _, new in change(new) }
        // A check-in asked for the field back (find-refocus-after-check-in), with the whole query selected so typing replaces
        // it. A focused field stays focused, so the keys never drop. The selection is set on the next turn, after the focus.
        .onChange(of: refocus) { _, _ in
            focused = true
            Task { selection = TextSelection(range: text.startIndex..<text.endIndex) }
        }
    }

    @ViewBuilder private var clearSlot: some View {
        if text.isEmpty {
            Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
        } else {
            Button { selection = nil; text = "" } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Parchment.paper)
                    .frame(width: 20, height: 20).background(Circle().fill(Parchment.inkSoft))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear search")
            .accessibilityIdentifier(FindPillID.clear)
        }
    }
}

extension EnvironmentValues {
    /// PackagesModel.refocusRequest: each move asks the pill, on either home, to take focus again.
    @Entry var findRefocus = 0
}

/// The pill's height, and the room it takes at the foot of the open Duo's list: the bar, 8 pt, the pill and 8 pt above it.
enum FindPillMetrics {
    static let height: CGFloat = 48
    static var duoRoom: CGFloat { DuoBarMetrics.height + 8 + height + 8 }
}

extension View {
    /// The Find pill 8pt above the tab bar, and a clear stretch of list above it. The bottom inset moves the last card clear
    /// of the pill, and the pill lifts above the keyboard with it. `show` is false on a ledger with no items and on the open
    /// Duo.
    func findPill(show: Bool, query: String, change: @escaping (String) -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if show { FindPill(query: query, change: change).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8) }
        }
    }

    /// The pill on the open Duo: on the right page, 8 pt above the custom bar (`DuoBarMetrics.height` up from the window's
    /// bottom), so it never crosses the fold. `right` is the right page's rect in window points, nil on one page, where this
    /// draws nothing. An overlay, not an inset: the bar's own room is a scroll margin for the same reason (DuoSystemBar).
    /// The overlay reads the window's bottom (`ignoresSafeArea(.container)`) and the keyboard still lifts it. Apply it to the
    /// view that fills the window.
    func findPillOnDuo(show: Bool, right: CGRect?, query: String, change: @escaping (String) -> Void) -> some View {
        overlay {
            Color.clear.overlay(alignment: .bottomLeading) {
                if show, let right {
                    FindPill(query: query, change: change)
                        .frame(width: right.width - 32)
                        .padding(.leading, right.minX + 16)
                        .padding(.bottom, DuoBarMetrics.height + 8)
                }
            }
            .ignoresSafeArea(.container, edges: .bottom)
        }
    }
}
