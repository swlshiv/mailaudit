import ManifestKit
import SwiftUI

/// The floating search pill of the Packages tab (src/app.jsx `.mdl-pill`; phone-nav-is-bottom-bar, Find). The screen
/// holds `text`; the pill writes what is typed into it. A clear button shows while the field holds text (owner item 46,
/// answer a, 2026-11-08 10:55 CST; departs from the web's `.mdl-pill`, whose input has none). It sets the text to "", as the
/// empty list's Clear search does. Its 44 x 44 slot is laid out while the field is empty too, as a clear spacer, so the
/// field never changes width as the first character lands (no-layout-shift-under-pointer).
///
/// The field is `FindField`, a text view of our own, 44pt tall or more with its text in the middle. A SwiftUI field's hit
/// region is as tall as its lines, so one line is under the 44pt the accessibility audit asks (measured), and reserved
/// lines top-align the typed one. The text wraps, and the field grows up to three lines; at accessibility sizes it holds
/// one. The web's input is one line that scrolls sideways. The whole pill takes a tap and focuses the field. The Return key
/// submits: it adds no newline and puts the keys away.
struct FindPill: View {
    @Binding var text: String
    /// Written for the screen: true while the field holds the keys.
    @Binding var holdsKeys: Bool
    @State private var focused = false
    @Environment(\.findRefocus) private var refocus
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The web's words at normal sizes. At accessibility sizes the sentence is cut, because the placeholder holds one line,
    /// so the short word keeps every letter.
    private var promptText: String { typeSize.isAccessibilitySize ? "Find" : "Find card, set, seller, order" }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 20)).foregroundStyle(Parchment.inkSoft)
                .accessibilityHidden(true)
            FindField(text: $text, focused: $focused, refocus: refocus, prompt: promptText,
                      mostLines: typeSize.isAccessibilitySize ? 1 : 3, typeSize: typeSize)
                // Drawn only: the field itself says the prompt to VoiceOver, as its hint.
                .overlay(alignment: .leading) {
                    if text.isEmpty {
                        Text(promptText).font(.cochin(16, relativeTo: .body)).foregroundStyle(Parchment.inkSoft).lineLimit(1)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
            clearSlot
        }
        // 2pt above and below the 44pt field makes the pill's 48pt (FindPillMetrics.height).
        .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 2)
        .frame(maxWidth: .infinity, minHeight: FindPillMetrics.height)
        // Opaque paper, no material: list text under a translucent pill shows through and fails the contrast audit.
        .background(Capsule().fill(Parchment.paper))
        .overlay(Capsule().strokeBorder(focused ? Parchment.accent : Parchment.line, lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture { focused = true }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(FindPillID.pill)
        .onChange(of: focused) { _, now in holdsKeys = now }
        .onDisappear { holdsKeys = false }
    }

    @ViewBuilder private var clearSlot: some View {
        if text.isEmpty {
            Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
        } else {
            Button { text = "" } label: {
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

/// The pill's field. `focused` is true while it holds the keys, and setting it true takes them. A move of `refocus` takes
/// them too and selects the whole text.
private struct FindField: UIViewRepresentable {
    @Binding var text: String
    @Binding var focused: Bool
    let refocus: Int
    let prompt: String
    /// The lines the field grows to. Longer text scrolls inside it.
    let mostLines: Int
    /// Held so that a change of text size lays the field out again.
    let typeSize: DynamicTypeSize

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> CentredTextView {
        let view = CentredTextView(usingTextLayoutManager: false)
        view.delegate = context.coordinator
        view.adjustsFontForContentSizeCategory = true
        view.textContainer.lineFragmentPadding = 0
        view.textContainerInset = .zero
        view.backgroundColor = .clear
        view.tintColor = UIColor(Parchment.accent)
        view.contentInsetAdjustmentBehavior = .never
        view.showsVerticalScrollIndicator = false
        view.scrollsToTop = false  // a second view that claims the status bar tap would stop the list taking it
        view.returnKeyType = .search
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.autocapitalizationType = .none
        view.accessibilityIdentifier = FindPillID.field
        view.accessibilityLabel = "Search"
        view.write(text)
        return view
    }

    func updateUIView(_ view: CentredTextView, context: Context) {
        context.coordinator.field = self
        view.accessibilityHint = text.isEmpty ? prompt : nil
        // Text from outside. Half-composed input is left alone, unless the outside text is a clear.
        if view.text != text, view.markedTextRange == nil || text.isEmpty { view.write(text) }
        view.setNeedsLayout()
        view.invalidateIntrinsicContentSize()
        // One turn later: taking the keys during a view update would write state inside it. The binding is read again then, so
        // keys that were put away in between stay away.
        if focused, !view.isFirstResponder {
            let coordinator = context.coordinator
            Task { @MainActor in if coordinator.field.focused { view.becomeFirstResponder() } }
        }
        // A check-in asked for the field back (find-refocus-after-check-in): the keys, then the whole query selected, so
        // typing replaces it. A field that holds the keys keeps them. `selectedRange` opens no edit menu. One turn later,
        // for the same reason as above.
        if context.coordinator.refocus != refocus {
            context.coordinator.refocus = refocus
            Task { @MainActor in
                if !view.isFirstResponder { view.becomeFirstResponder() }
                view.selectedRange = NSRange(location: 0, length: view.text.utf16.count)
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CentredTextView, context: Context) -> CGSize? {
        // With no width proposed, the one the field has now: a made-up narrow width would wrap the text and grow the field.
        let width = proposal.width ?? uiView.bounds.width
        return CGSize(width: width, height: uiView.height(width: width, mostLines: mostLines))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var field: FindField
        /// The last `refocus` acted on. It starts at the one the field was made with, so a new field takes no keys.
        var refocus: Int
        init(_ field: FindField) { self.field = field; refocus = field.refocus }

        // Each writes only a change, so a call that only repeats the value writes no state during a view update.
        func textViewDidBeginEditing(_ view: UITextView) { if !field.focused { field.focused = true } }
        func textViewDidEndEditing(_ view: UITextView) { if field.focused { field.focused = false } }
        func textViewDidChange(_ view: UITextView) { if field.text != view.text { field.text = view.text } }

        /// Return, or a paste that holds newlines: the text goes in without them and the keys go away.
        func textView(_ view: UITextView, shouldChangeTextIn range: NSRange, replacementText: String) -> Bool {
            guard replacementText.contains("\n") else { return true }
            let joined = (view.text as NSString).replacingCharacters(in: range, with: replacementText)
                .replacingOccurrences(of: "\n", with: "")
            (view as? CentredTextView)?.write(joined)
            field.text = joined
            view.resignFirstResponder()
            return false
        }
    }
}

/// A text view that keeps its text in the middle of its box, and scrolls once the text is taller than the box.
private final class CentredTextView: UITextView {
    private var lineHeight: CGFloat { (font ?? .systemFont(ofSize: 16)).lineHeight }

    /// Writes the text, then its face and colour.
    func write(_ new: String) {
        text = new
        font = UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont(name: "Cochin", size: 16) ?? .systemFont(ofSize: 16))
        textColor = UIColor(Parchment.ink)
        setNeedsLayout()
    }

    /// 44pt or more, grown to the text, up to `mostLines`.
    func height(width: CGFloat, mostLines: Int) -> CGFloat {
        let least: CGFloat = 44
        guard width > 0, width < .infinity else { return max(least, ceil(lineHeight)) }
        // The text's height without the inset: the inset is the centring, and counting it would grow the box on each pass.
        let fit = sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let words = fit - textContainerInset.top - textContainerInset.bottom
        return max(least, ceil(min(words, lineHeight * CGFloat(mostLines))))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutManager.ensureLayout(for: textContainer)
        let used = max(lineHeight, layoutManager.usedRect(for: textContainer).height)
        let inset = max(0, (bounds.height - used) / 2)
        if abs(textContainerInset.top - inset) > 0.25 { textContainerInset = UIEdgeInsets(top: inset, left: 0, bottom: inset, right: 0) }
        // Text that fits has nowhere to scroll: an offset left from longer text would put it off centre.
        if inset > 0, contentOffset.y != 0 { contentOffset = .zero }
    }
}

/// The find row's height, and the room it takes at the foot of the open Duo's list: the bar, 8 pt, the row and 8 pt above it.
enum FindPillMetrics {
    static let height: CGFloat = 48
    /// Where the row's top stands above the open Duo's page foot: the bar, 8 pt and the row.
    static var duoTop: CGFloat { DuoBarMetrics.height + 8 + height }
    static var duoRoom: CGFloat { duoTop + 8 }
    /// The room the row takes at the foot of the phone's list: 8 pt above it, the row, 8 pt below it. The list holds it as
    /// padding inside its content: a scroll margin or a safe-area inset of the same height makes the pinned-head audit flag the
    /// card header's Dynamic Type (measured, MastheadBackupUITests testAccessibilityAuditWithTheRunningHeadPinned).
    static var phoneRoom: CGFloat { height + 16 }
}

extension View {
    /// The find row of Packages and Tally (src/app.jsx `.mdl-find`; phone-nav-is-bottom-bar): the Filters button and the
    /// Find pill 8 pt above the tab bar, drawn over the list, which holds room at its foot so the last card clears them. The
    /// row lifts above the keyboard with the safe area. The Filters popover rises from it. `page` is the open Duo's page the
    /// row sits on, in window points, so it never crosses the fold; nil on one page. Apply it to the view that fills the
    /// window.
    func findRow(show: Bool, page: CGRect?, rows: FilterRows, open: Binding<Bool>,
                 text: Binding<String>, holdsKeys: Binding<Bool>) -> some View {
        modifier(FindRow(show: show, page: page, rows: rows, open: open, text: text, holdsKeys: holdsKeys))
    }
}

private struct FindRow: ViewModifier {
    let show: Bool
    let page: CGRect?
    let rows: FilterRows
    @Binding var open: Bool
    @Binding var text: String
    @Binding var holdsKeys: Bool
    @State private var height = FindPillMetrics.height
    @State private var exactOpen = false

    func body(content: Content) -> some View {
        content
            // An overlay, not an inset: the bar's own room is a scroll margin for the same reason (DuoSystemBar). On two pages
            // it reads the window's bottom (`ignoresSafeArea(.container)`), and the keyboard still lifts it.
            .overlay {
                Color.clear.overlay { if show { row } }
                    .ignoresSafeArea(.container, edges: page == nil ? [] : .bottom)
            }
            .onChange(of: show) { _, now in if !now { open = false } }
            .onDisappear { open = false }  // a change of tab shuts the popover
    }

    private var row: some View {
        GeometryReader { space in
            let width = (page?.width ?? space.size.width) - 32
            let leading = (page?.minX ?? 0) + 16
            // 8 pt above the tab bar; on two pages the custom bar is drawn over this space, so its height too.
            let bottom = page == nil ? 8 : DuoBarMetrics.height + 8
            ZStack(alignment: .bottomLeading) {
                if open {
                    // A tap outside the popover shuts it and reaches nothing under it, so it never checks a line in.
                    Color.clear.contentShape(Rectangle()).onTapGesture { open = false }
                        .ignoresSafeArea(.container)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    if open {
                        FiltersPopover(rows: rows, room: space.size.height - bottom - height - 16, close: { open = false },
                                       exactOpen: $exactOpen)
                            .frame(width: min(400, width))
                            .overlay(alignment: .bottomLeading) { tail }
                    }
                    HStack(spacing: 8) {
                        FiltersButton(count: rows.count, open: open) {
                            // The pill's keys go away, as a tap on a button does on the web.
                            if !open { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                            open.toggle()
                        }
                        FindPill(text: $text, holdsKeys: $holdsKeys)
                    }
                    .frame(width: width)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height = $0 }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(rows.tab == .tally ? "tally-find-row" : "packages-find-row")
                }
                // The button stays reachable beside the popover, so VoiceOver can shut it there.
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(open ? .isModal : [])
                .padding(.leading, leading).padding(.bottom, bottom)
            }
            .frame(width: space.size.width, height: space.size.height, alignment: .bottomLeading)
        }
    }

    /// The popover's tail, on the button's centre.
    private var tail: some View {
        Rectangle().fill(Parchment.paper)
            .frame(width: 14, height: 14)
            .overlay(alignment: .bottom) { Rectangle().fill(Parchment.color("edge")).frame(height: 1) }
            .overlay(alignment: .trailing) { Rectangle().fill(Parchment.color("edge")).frame(width: 1) }
            .rotationEffect(.degrees(45))
            .offset(x: FindPillMetrics.height / 2 - 7, y: 7)
            .accessibilityHidden(true)
    }
}
