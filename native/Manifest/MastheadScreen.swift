import ManifestKit
import SwiftUI

/// One tab's scroll, the same on all four: the masthead, the running-head slot, the sync advisory (not on
/// Ledger), the merge notice, then the tab's own content. The running head is an overlay, never part of the layout, so
/// pinning it moves nothing (masthead-running-head-sticky, no-layout-shift-under-pointer).
/// `masthead` is nil only on the Ledger tab of a ledger that will not open, which must still work
/// (recovery-control-not-state-gated).
struct MastheadScreen<Content: View>: View {
    let masthead: MastheadModel?
    let tab: MastheadTab
    /// The advisory line's source and its way out to the Sync panel. nil draws no line.
    var sync: SyncClient?
    var openSync: () -> Void = {}
    /// A drag on the scroll hides the keys at once (`.immediately`: `.interactively` waits for the finger to reach the keys). Off by default: only the Orphaned tab, whose composer's keys cover the tab bar, asks for it.
    var dismissesKeyboard = false
    /// Room at the scroll's foot that an overlay of the tab covers (the find row of Packages and Tally). A view the tab asks to keep in sight
    /// (`scrollTo`) is aligned at the point `bottomRoom` above the foot, which puts its foot about that far up (a little less
    /// for a tall view), so the overlay does not sit over it.
    var bottomRoom: CGFloat = 0
    /// How far above the open Duo's left page foot the floating merge notice stands: the reach of a row drawn over that foot (the find
    /// row of Tally), so the notice clears it. The list's own bottom margin must hold that row, and the room kept for the notice sits
    /// above the margin. 0 puts the notice at the foot. Not read on one page, where the notice is in the list.
    var noticeLift: CGFloat = 0
    /// True while this screen has a composer open: the floating notice is then not mounted, so it never covers the composer's Save,
    /// Cancel or card count, and the tab's error bar stays at the foot instead of standing above it. Nothing moves when a notice
    /// lands while the composer is open (no-layout-shift-under-pointer); the bar and the list room adjust when the composer opens
    /// or closes. The web places the notice in flow above the composer instead.
    var noticeHeld = false
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.duoSpread) private var spread
    /// The merge notice's source, from RootView. Not `sync`: Ledger has no advisory line, and it does have the notice.
    @Environment(SyncClient.self) private var noticeSource: SyncClient?
    @State private var headHeight: CGFloat = 0
    @State private var scrollHeight: CGFloat = 0
    /// The height of the merge notice's slot on one page; 0 with none.
    @State private var noticeHeight: CGFloat = 0
    /// The open Duo's floating notice: its height now, 0 with none.
    @State private var floatHeight: CGFloat = 0
    /// The room at the foot of the open Duo's left list for that notice. It is there before a notice and never shrinks, so
    /// no row moves when one lands or leaves (no-layout-shift-under-pointer).
    @State private var floatRoom = MergeNoticeBar.shortHeight
    @State private var pinned = false
    @State private var position = ScrollPosition()
    // The live content offset. A box, so a write each scroll frame does not redraw the content.
    @State private var offset = ScrollOffset()

    /// Where `scrollToUpper` puts a view: the point a third of the way down it meets the point a third of the way down the scroll, so a
    /// card shorter than the space above the keys, less the pinned head, shows its top and lands clear of the keys and the pill below (a taller
    /// card's top can stand under the head; no test covers that).
    private static var upperAnchor: UnitPoint { UnitPoint(x: 0.5, y: 0.35) }

    /// The web's in-flow `.mdl-sticky`: the 46pt running head and its 1pt rule. A height, not a spacing.
    private static var slot: CGFloat { RunningHead.height + 1 }

    var body: some View {
        // The scroll closure runs off the main actor, so it reads a copy of the height, never the state.
        let pinAt = headHeight
        // One unit point for the view and the scroll: 1 is the foot, less than 1 stands `bottomRoom` higher.
        let keepAnchor = UnitPoint(x: 0.5, y: scrollHeight > 0 ? max(0, 1 - bottomRoom / scrollHeight) : 1)
        // On the open Duo spread the scroll keeps no position binding and no offset tracking, so it scrolls as it did before scrollBy
        // existed. Whether the binding caused the spread's flat Orphaned failure is unproven.
        let offSpread = spread.pages(for: tab.duoTab) == nil
        // How far this screen's bottom guide stands above its foot: the floating notice's height when the notice stands at the foot.
        // TallyView and OrphanedView lay their error bar on that guide, so the bar sits above the notice and neither covers the
        // other. A notice lifted above a find row (`noticeLift`) leaves the foot to the error bar, so the guide stays. DuoPages
        // sets the guide back to the foot, or the page itself would move.
        // While the composer holds the notice there is nothing for the bar to clear, so it stays at the foot and covers no composer control.
        let raise = offSpread || noticeLift > 0 || noticeHeld ? 0 : floatHeight
        // Two typed constants, not a ternary of two closure literals: a literal in a ternary is not inferred @MainActor @Sendable, which the
        // environment value needs, and the compiler then refuses the conversion.
        let scrollByReal: @MainActor @Sendable (CGFloat) -> Void = { dy in
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { position.scrollTo(y: offset.y + dy) }
        }
        let scrollByNone: @MainActor @Sendable (CGFloat) -> Void = { _ in }
        // The same move with no animation, so a row that stays in place is never seen to move. It stops at the top and returns
        // how far it went. One page only: on the spread the notice is out of the flow.
        let holdRows: @MainActor @Sendable (CGFloat) -> CGFloat = { dy in
            let by = max(dy, -max(offset.y, 0))
            if by != 0 { position.scrollTo(y: offset.y + by) }
            return by
        }
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let masthead {
                    MastheadView(model: masthead, tab: tab)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { headHeight = $0 }
                    Color.clear.frame(height: Self.slot).accessibilityHidden(true)
                }
                if let sync { SyncAdvisoryLine(sync: sync, open: openSync) }
                if offSpread { MergeNoticeSlot(source: noticeSource, height: $noticeHeight, move: holdRows) }
                content
                // Added to the bar's scroll margin (DuoSystemBar), which keeps the last row clear of the error bar.
                if !offSpread { Color.clear.frame(height: floatRoom).accessibilityHidden(true) }
            }
            // Room to scroll by the notice's height, so a list too short to scroll can still keep its rows in place.
            .frame(minHeight: offSpread && noticeHeight > 0 ? scrollHeight + noticeHeight : nil, alignment: .top)
        }
        .modifier(ScrollByTracking(on: offSpread, position: $position, offset: offset))
        .scrollDismissesKeyboard(dismissesKeyboard ? .immediately : .automatic)
        // A tab's content asks for a view by id (a focused field, its Save) to be kept above the keyboard.
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { scrollHeight = $0 }
        .environment(\.scrollTo, { id in withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { proxy.scrollTo(id, anchor: keepAnchor) } })
        .environment(\.scrollToUpper, { id in withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { proxy.scrollTo(id, anchor: Self.upperAnchor) } })
        // A tab's content asks to be moved by a distance: it knows where its view lies and where the keys start, which an id cannot say.
        .environment(\.scrollBy, offSpread ? scrollByReal : scrollByNone)
        // Pinned once the slot's top has passed the scroll view's top edge. A short tab never scrolls that far.
        .onScrollGeometryChange(for: Bool.self, of: { pinAt > 0 && $0.contentOffset.y + $0.contentInsets.top >= pinAt }) { pinned = $1 }
        // On the open Duo's spread the notice floats on the left page, at the foot or `noticeLift` above it, clear of the tab's error bar and
        // find row, and no row moves.
        .overlay(alignment: .bottom) {
            if !offSpread {
                // Held: not mounted (an opacity-0, accessibility-hidden copy is still read: see the running head below).
                if !noticeHeld {
                    MergeNoticeBar(source: noticeSource)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) {
                            floatHeight = $0
                            floatRoom = max(floatRoom, $0)
                        }
                        .padding(.bottom, noticeLift)
                }
            }
        }
        .overlay(alignment: .top) {
            // Mounted only while pinned: an opacity-0, accessibility-hidden copy was still read by the audit.
            ZStack {
                if let masthead, pinned {
                    RunningHead(figure: masthead.runningFigure).transition(.opacity.combined(with: .offset(y: -3)))
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: pinned)
        }
        }
        .alignmentGuide(.bottom) { $0[.bottom] - raise }
    }
}

/// The merge sentence of the last adopted reply with its Dismiss (the web's `Notice` of `importMsg`, src/app.jsx).
private struct MergeNoticeBar: View {
    /// A notice whose sentence is no taller than the 44pt dismiss: that, the bar's 4pt above and below, and the 8pt and 12pt
    /// around the bar. A taller notice is measured.
    static let shortHeight: CGFloat = 44 + 4 + 4 + 8 + 12

    let source: SyncClient?

    var body: some View {
        // Always mounted, 0pt tall with no notice, so a change of height is measured.
        VStack(spacing: 0) {
            if let source, let line = source.mergeNotice {
                UndoNoticeBar(line: line, undoID: "merge-notice", dismiss: { source.dismissMergeNotice() })
                    .accessibilityElement(children: .contain)  // else the identifier below replaces the dismiss button's
                    .accessibilityIdentifier("merge-notice")
                    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The merge notice in the scroll's flow, on one page. No row below it may move (no-layout-shift-under-pointer). When it
/// grows, `move` scrolls the same distance. When a reply or Dismiss takes height away, `move` scrolls back as far as the top
/// allows, and the slot keeps the rest as empty room until the tab is left.
private struct MergeNoticeSlot: View {
    let source: SyncClient?
    /// The slot's height. The screen keeps as much scroll room.
    @Binding var height: CGFloat
    /// Scrolls by this many points and returns how far it went.
    let move: @MainActor (CGFloat) -> CGFloat
    /// The notice's own height, 0 with none.
    @State private var natural: CGFloat = 0

    var body: some View {
        MergeNoticeBar(source: source)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { old, new in
                natural = new
                // The first measure has old == new: no row was in view before it.
                let was = max(height, old)
                height = new == old ? new : was + move(new - was)
            }
            .frame(minHeight: height, alignment: .top)
            .onDisappear { height = natural }
    }
}

/// A reference to the scroll view's current offset: ScrollPosition has no relative scroll, so scrollBy adds to this.
/// `y` is 0 at rest at the top, the measure `scrollTo(y:)` takes, so the top inset is added back.
private final class ScrollOffset { var y: CGFloat = 0 }

/// The position binding and the offset tracking that scrollBy needs, applied only when `on`. A modifier, so the scroll view's own
/// modifier chain stays one chain.
private struct ScrollByTracking: ViewModifier {
    let on: Bool
    @Binding var position: ScrollPosition
    let offset: ScrollOffset

    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content
                .scrollPosition($position)
                .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { offset.y = $1 }
        } else {
            content
        }
    }
}

private extension MastheadTab {
    /// The Duo tab this masthead tab draws, to ask the spread whether it is open on two pages.
    var duoTab: DuoTab {
        switch self {
        case .ledger: .ledger
        case .orphaned: .orphaned
        case .tally: .tally
        case .packages: .packages
        }
    }
}

extension EnvironmentValues {
    /// Scrolls the enclosing MastheadScreen so the view with this id sits at the bottom of the space above the keyboard.
    @Entry var scrollTo: (String) -> Void = { _ in }
    /// Scrolls the enclosing MastheadScreen so the view with this id stands in the upper part of the space above the keyboard, for a view
    /// (a card) that must be seen from its top. Packages' typed search uses it for its first match.
    @Entry var scrollToUpper: (String) -> Void = { _ in }
    /// Scrolls the enclosing MastheadScreen's content up by this many points (down when negative). Call it on the main actor.
    @Entry var scrollBy: @MainActor (CGFloat) -> Void = { _ in }
}

/// The letterhead's short form: seal, name and the two figures that matter, pinned over the scrolled list.
/// Only opacity and a 3pt offset change, so its height never does; until it pins it is not mounted, so it takes
/// no tap and is not in the accessibility tree, and the audit never reads a second, invisible "Manifest".
private struct RunningHead: View {
    static let height: CGFloat = 46
    /// No shrunk text in the head goes below this size, at any Dynamic Type size.
    private static let smallestText: CGFloat = 10
    let figure: String
    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 16
    @ScaledMetric(relativeTo: .caption) private var figureSize: CGFloat = 11

    var body: some View {
        HStack(spacing: 8) {
            WaxSeal(size: 22).accessibilityHidden(true)
            MastheadPaint.style(.runningTitle).text("Manifest", size: 16, relativeTo: .headline)
                .lineLimit(1).minimumScaleFactor(min(1, Self.smallestText / titleSize))
            Spacer(minLength: 0)
            if !figure.isEmpty {
                MastheadPaint.style(.runningFigure).text(figure, size: 11, relativeTo: .caption)
                    .lineLimit(1).minimumScaleFactor(min(1, Self.smallestText / figureSize))
            }
        }
        .padding(.horizontal, 16)
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
        .background(Parchment.paper, ignoresSafeAreaEdges: .top)
        .overlay(alignment: .bottom) { Rectangle().fill(Parchment.line).frame(height: 1) }
        .contentShape(Rectangle())  // pinned, it takes the taps the web's pointer-events: auto takes
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("running-head")
    }
}
