import ManifestKit
import SwiftUI

// The book spine of a foldable (duo-card-in-hand). The root reads the hinge and the fold, publishes them, and on two
// pages side by side swaps the system tab bar for one under the right page. Copied from degen's DuoSpine, not imported.
// On a device without a fold in the window, every value here stays `.single` and nothing moves.

extension EnvironmentValues {
    /// The hinge, as the root last read it. `.none` on a device without one.
    @Entry var duoHinge: DuoHinge = .none
    /// The split of the root, in window points. `.single` on one page.
    @Entry var duoSpread: DuoSpread = .single
    /// True while the custom tab bar is up and the system bar is hidden.
    @Entry var duoCustomBar = false
}

extension DuoSpread {
    /// The two pages side by side when `tab` spreads, else nil. Tally, Orphaned and the Packages list ask here, so held tall
    /// they keep one page. Card in Hand, which also stacks, asks `pageRects(for:)`.
    func pages(for tab: DuoTab) -> (left: CGRect, right: CGRect)? {
        guard case .sideBySide = self else { return nil }
        return pageRects(for: tab)
    }
}

/// A tab's two pages with the fold strip between them empty. Side by side each page is as wide as the spread says.
/// Stacked, `right` is above the fold and `left` below it.
struct DuoPages<Left: View, Right: View>: View {
    let pages: (left: CGRect, right: CGRect)
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right
    /// This view's top in window points, the space of `pages`: stacked, the top page ends at the fold, not a page height down.
    @State private var top: CGFloat = 0
    @Environment(\.duoSpread) private var spread
    /// The keys' reported top in window points, nil with the keys down.
    @State private var keyboardTop: CGFloat?

    var body: some View {
        if pages.right.maxY <= pages.left.minY { stacked } else { sideBySide }
    }

    private var stacked: some View {
        let split = spread.stackedPages(keyboardTop: keyboardTop) ?? (top: pages.right, bottom: pages.left)
        return VStack(spacing: 0) {
            // Clipped at the fold in every keyboard state, and kept in one view tree as the keys come and go, so the query field
            // keeps its focus. Content taller than the page runs off its bottom, never its head.
            right.frame(height: max(0, split.top.maxY - top), alignment: .top).clipped()
            Color.clear.frame(height: split.bottom.minY - split.top.maxY)
            // The rest, which the keys shorten from below. The system bar is under this page, so it keeps the safe area.
            left.frame(maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).minY }) { top = $0 }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { keyboardTop = $0.keysTop }
    }

    private var sideBySide: some View {
        HStack(spacing: 0) {
            // The bar sits under the right page only, and its inset lives inside each tab (DuoSystemBar), so the left page takes it back.
            // .container only: the keyboard region stays as SwiftUI sets it.
            left.frame(width: pages.left.width).ignoresSafeArea(.container, edges: .bottom)
            Color.clear.frame(width: pages.right.minX - pages.left.maxX)
            right.frame(width: pages.right.width)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension Notification {
    /// A keyboard notification's reported keys' top in window points, nil when they are down. The frame arrives in screen points.
    @MainActor var keysTop: CGFloat? {
        guard let end = (userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue,
              let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .flatMap(\.windows).first(where: \.isKeyWindow)
        else { return nil }
        let top = window.convert(end, from: window.screen.coordinateSpace).minY
        return top < window.bounds.maxY ? top : nil
    }
}

/// The view's size and the fold regions that cross it, in its own space.
struct DuoFold: Equatable {
    var size = CGSize.zero
    var folds: [CGRect] = []
}

/// One button of the custom bar. The title is also the button's accessibility label.
struct DuoBarItem<ID: Hashable> {
    let id: ID
    let title: String
    let symbol: String
    var badge = 0
}

extension View {
    /// Reads the hinge and the fold, publishes `duoHinge` and `duoSpread` to the views below, and on two pages side by side
    /// draws `items` as a tab bar under the right page. Apply once, outside the TabView.
    func duoSpine<ID: Hashable>(selection: Binding<ID>, items: [DuoBarItem<ID>]) -> some View {
        modifier(DuoSpine(selection: selection, items: items))
    }

    /// Hides the system tab bar while the custom one shows. Apply inside each tab, as a bar's visibility is read from the tab's content.
    /// Also keeps the system bar horizontal where iOS 27.1 offers a vertical one. It applies in every pose: a hidden bar has no
    /// layout to change, and the stacked poses and the closed outer screen need the bottom bar (duo-card-in-hand).
    func duoSystemBar() -> some View { modifier(DuoSystemBar()) }
}

private struct DuoSystemBar: ViewModifier {
    @Environment(\.duoCustomBar) private var custom

    func body(content: Content) -> some View {
        content.toolbarVisibility(custom ? .hidden : .automatic, for: .tabBar).duoHorizontalBars()
            // The bar floats over the right page. The room is a scroll margin, not an inset: an inset shrinks the layout box, and with
            // the keys up it stacked on the keyboard's own avoidance and dropped taps in the band above them (duo-card-in-hand).
            .contentMargins(.bottom, custom ? DuoBarMetrics.height : 0, for: .scrollContent)
    }
}

private extension View {
    @ViewBuilder func duoHorizontalBars() -> some View {
        if #available(iOS 27.1, *) { toolbarVerticalBehavior(.disabled) } else { self }
    }

    func onDuoFoldChange(_ action: @escaping (DuoFold) -> Void) -> some View {
        onGeometryChange(for: DuoFold.self) { DuoFold(size: $0.size, folds: divisions($0)) } action: { action($0) }
    }
}

/// The fold regions, framed in the proxy's space. None before iOS 27.1.
private func divisions(_ proxy: GeometryProxy) -> [CGRect] {
    if #available(iOS 27.1, *) {
        // includeInactive: without it the app found no fold at flat (180 degrees) and showed one page (degen, measured on the 27.1 sim).
        // DuoSpread.layout gates the split on the hinge, so a fold frame alone never splits a closed or outer screen.
        return proxy.reservedRegions(kind: .division, options: .includeInactive).map(\.frame)
    }
    return []
}

private struct DuoSpine<ID: Hashable>: ViewModifier {
    @Binding var selection: ID
    let items: [DuoBarItem<ID>]
    @State private var hinge = DuoHinge.none
    @State private var fold = DuoFold()

    func body(content: Content) -> some View {
        let spread = DuoSpread.layout(window: fold.size, folds: fold.folds, hinge: hinge)
        let bar = DuoTabBar.frame(in: spread, height: DuoBarMetrics.height)
        hingeReader(content)
            .environment(\.duoHinge, hinge)
            .environment(\.duoSpread, spread)
            .environment(\.duoCustomBar, bar != nil)
            // One host measures the window and draws the bar, so both share one space. A GeometryReader that ignores the safe area
            // measures the whole window.
            .overlay {
                GeometryReader { _ in
                    Color.clear
                        .onDuoFoldChange { fold = $0 }
                        .overlay(alignment: .topLeading) {
                            if let bar {
                                DuoBar(selection: $selection, items: items)
                                    .frame(width: bar.width, height: bar.height)
                                    .offset(x: bar.minX, y: bar.minY)
                            }
                        }
                }
                .ignoresSafeArea()
            }
    }

    // UIHingeInteraction.h says its handler "is invoked with the initial hinge state, and again whenever there is an update",
    // so the probe is the one writer of the hinge state.
    @ViewBuilder private func hingeReader(_ content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.background(HingeProbe(hinge: $hinge))
        } else {
            content
        }
    }
}

/// An empty view that carries a UIHingeInteraction, the one hinge source: it reports the first state and every update.
@available(iOS 27.1, *)
private struct HingeProbe: UIViewRepresentable {
    @Binding var hinge: DuoHinge

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.addInteraction(UIHingeInteraction { _, update in
            hinge = DuoHinge(status: update.hinge?.status, closed: .closed, partiallyOpen: .partiallyOpen, fullyOpen: .fullyOpen)
        })
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

/// The custom bar's pill and the gap under it, from the mockup.
/// The open Duo bar's size, read also by the Find pill on Packages, which sits 8 pt above it (FindPill.swift).
enum DuoBarMetrics {
    static let pill: CGFloat = 64
    static let lift: CGFloat = 12
    static var height: CGFloat { pill + lift }
}

/// The tab bar of the open Duo (mockup pose 11, option a): a paper pill, 24 pt in from the page edges and 12 pt up from the bottom.
/// The outer view is the whole strip under the right page, so the identifier frames the page width.
private struct DuoBar<ID: Hashable>: View {
    @Binding var selection: ID
    let items: [DuoBarItem<ID>]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.id) { item in
                let on = item.id == selection
                let tint = on ? Parchment.accent : Parchment.inkSoft
                // The title is drawn beside the button, not in it: SwiftUI folds a button's text into the button, and the
                // title needs its own element (duo-tab-title). The button keeps a hidden copy, so its layout is unchanged.
                ZStack {
                    Button { selection = item.id } label: {
                        VStack(spacing: 4) {
                            // A fixed icon box, so every title shares one baseline (the mockup's 22 pt icon box).
                            Image(systemName: item.symbol).font(.system(size: 20)).frame(width: 22, height: 22)
                            Text(item.title).font(.cochin(12, relativeTo: .caption)).hidden()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .foregroundStyle(tint)
                        .background(on ? Parchment.card.opacity(0.9) : .clear, in: Capsule())
                        .overlay(alignment: .top) { badge(item.badge) }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    // The bar's text is capped at the default size (below), so at larger sizes a long press shows the tab big instead.
                    .accessibilityShowsLargeContentViewer { Label(item.title, systemImage: item.symbol) }
                    .accessibilityValue(item.badge > 0 ? "\(item.badge)" : "")
                    .accessibilityAddTraits(on ? .isSelected : [])
                    VStack(spacing: 4) {
                        Color.clear.frame(width: 22, height: 22)
                        Text(item.title).font(.cochin(12, relativeTo: .caption)).foregroundStyle(tint)
                            .fixedSize()
                            .accessibilityIdentifier("duo-tab-title:\(item.title)")
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        // The pill is a fixed 64 pt and the web bar's labels are fixed-size, so the text stops growing at the default size
        // (duo-card-in-hand). Larger text would clip every label.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(4)
        .frame(height: DuoBarMetrics.pill)
        .background(.ultraThinMaterial, in: Capsule())
        .background(Parchment.paper.opacity(0.62), in: Capsule())
        .overlay(Capsule().strokeBorder(Parchment.line, lineWidth: 1))
        .shadow(color: Parchment.shadow, radius: 8, y: 4)
        .padding(.horizontal, 24)
        .padding(.bottom, DuoBarMetrics.lift)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duo-tab-bar")
    }

    /// The same red as the system bar's badge (Parchment.paintTabBadge).
    @ViewBuilder private func badge(_ count: Int) -> some View {
        if count > 0 {
            Text("\(count)").font(.mono(10, relativeTo: .caption2)).padding(.horizontal, 4)
                .foregroundStyle(Parchment.badgeText)
                .background(Parchment.badgeFill, in: Capsule())
                .offset(x: 14, y: 4)
        }
    }
}
