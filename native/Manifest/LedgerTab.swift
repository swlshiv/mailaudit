import ManifestKit
import SwiftUI
import UIKit

/// A token of shared/tokens.json as a colour, for a part of the Ledger tab; clear when the part has no paint.
private func paint(_ part: LedgerPaint.Part, armed: Bool = false) -> Color {
    LedgerPaint.token(part, armed: armed).map(Parchment.color) ?? .clear
}

/// The Ledger tab: the Canceled card, the Data group (Sync, Recent, History, Backup), the Find group (Keep typing) and the Reset
/// box (ledger-tab-holds-options). The card and the Find group show only with items. The Canceled page is pushed over it.
/// History and Reset read their stores whether or not the ledger opened (recovery-control-not-state-gated);
/// Sync has no row when the ledger will not open, because the app then starts no sync client.
/// An ask arms in place and has its own Cancel; no native dialog appears (no-native-dialogs). Sync, Recent and History close one another (history-sync-close-each-other).
struct LedgerTab: View {
    let masthead: MastheadModel?
    let store: LedgerStore?
    let versions: VersionsModel?
    /// The Recent cell and panel; nil while the ledger is not open.
    let recent: RecentModel?
    /// The canceled orders and "Keep typing", shared with the Packages and Tally models.
    let options: ViewOptions
    /// Whether the ledger holds any item: the Canceled card and the Find group are drawn only then.
    let hasItems: Bool
    /// nil when the app runs without a sync client: the Sync row is then not drawn.
    let sync: SyncClient?
    /// The photo run's line and its Stop bar sit at the top of the Sync panel, as the web puts photoSync and photoMsg.
    let photos: PhotoKit?
    /// Whether the Sync panel is open. The advisory line on a working screen opens it from outside.
    @Binding var syncOpen: Bool
    /// Whether the Canceled page is pushed.
    @Binding var canceledOpen: Bool
    /// Called after a reset or restore changed the ledger, so every tab reads it again.
    let onLedgerChange: () async -> Void
    @State private var shared: SharedFile?
    @State private var failure: String?
    @State private var historyOpen = false
    @State private var undoFailure: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var openRow: String?

    var body: some View {
        // The one navigation stack of the app: the Canceled page takes the system bar and its edge swipe back.
        NavigationStack {
            ledger
                .parchmentPaper()
                .navigationTitle("Ledger")  // the pushed page's back button reads it; this screen draws no bar
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $canceledOpen) { CanceledPage(options: options).parchmentPaper() }
        }
    }

    private var ledger: some View {
        MastheadScreen(masthead: masthead, tab: .ledger) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Ledger").textCase(.uppercase).font(.mono(12, relativeTo: .caption)).tracking(3.6)
                        .foregroundStyle(paint(.title)).frame(maxWidth: .infinity)
                        .padding(.top, masthead == nil ? 16 : 0)
                        .accessibilityAddTraits(.isHeader)
                    if hasItems { canceledCard }
                }
                groupLabel("Data", id: "ledger-group-data")
                VStack(alignment: .leading, spacing: 0) {
                    if let sync { syncRow(sync) }
                    if let recent, recent.cellShown { recentRow(recent, first: sync == nil) }
                    if let versions { history(versions, first: sync == nil && recent?.cellShown != true) }
                    backup(first: sync == nil && versions == nil && recent?.cellShown != true)
                }
                .modifier(LedgerCard())
                if hasItems { findGroup }
                if let versions { resetBox(versions).padding(.top, 20) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .sheet(item: $shared) { ShareSheet(url: $0.url) }
        .onChange(of: syncOpen) { _, open in if open { closeHistory(); closeRecent() } }
    }

    private func closeHistory() {
        historyOpen = false
        openRow = nil
        versions?.cancelAsk()
    }

    private func closeRecent() {
        undoFailure = nil
        Task { try? await recent?.close() }  // an open still in flight too
    }

    // MARK: Recent

    /// The web's Recent row and its panel (src/app.jsx `toggleRecent`), in the page flow above History.
    private func recentRow(_ model: RecentModel, first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LedgerRow(title: "Recent", value: model.cellLive ? "Undo a tap" : "Nothing to undo", open: model.isOpen, id: "recent",
                      first: first, expandedValue: model.isOpen ? "expanded" : "collapsed") {
                if model.isOpen { closeRecent() } else {
                    syncOpen = false
                    closeHistory()
                    undoFailure = nil
                    Task {
                        do { try await model.open() } catch { undoFailure = "Could not read the list. \(error.localizedDescription)" }
                    }
                }
            }
            if model.isOpen {
                RecentPanel(days: model.days, failure: undoFailure ?? model.refreshError) { id in
                    Task {
                        do {
                            undoFailure = nil
                            if try await model.undo(id) { await onLedgerChange() }
                        } catch { undoFailure = "Could not undo. \(error.localizedDescription)" }
                    }
                }
            } else if let undoFailure {
                ErrorBox(text: undoFailure).padding(8)
            }
        }
    }

    private func groupLabel(_ title: String, id: String) -> some View {
        Text(title).textCase(.uppercase).font(.mono(11, relativeTo: .caption)).tracking(2.2)
            .foregroundStyle(paint(.groupLabel)).padding(.leading, 4).padding(.top, 16).padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(id)
    }

    // MARK: Canceled and Find

    /// The way into the canceled orders, shown at 0 too, so an import moves nothing (canceled-orders-leave-the-list).
    private var canceledCard: some View {
        LedgerRow(title: "Canceled", sub: "Kept for cross-checking refunds", value: "\(options.canceledCount)", open: false,
                  id: "canceled-card", valueID: "canceled-count", first: true, big: true) {
            canceledOpen = true
        }
        .modifier(LedgerCard())
    }

    /// "Keep typing", a setting of this device, in a group named for the Find pill it acts on (find-refocus-after-check-in).
    private var findGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            groupLabel("Find", id: "ledger-find-group")
            LedgerRow(title: "Keep typing",
                      sub: "After a check-in, the keyboard stays up while the search has text. This device only.",
                      id: "ledger-keep-typing", first: true,
                      isOn: Binding(get: { options.refocusAfterCheckIn }, set: { options.refocusAfterCheckIn = $0 })) {
                options.refocusAfterCheckIn.toggle()
            }
            .modifier(LedgerCard())
        }
    }

    // MARK: Sync

    private func syncRow(_ sync: SyncClient) -> some View {
        let state = sync.serverState
        let code = sync.lineCode(panelOpen: syncOpen, photosUnreadable: photos?.run.unreadable ?? false)
        let says = SyncPanel.row(state, open: syncOpen, lastSyncAt: sync.lastSyncAt, code: code)
        return VStack(alignment: .leading, spacing: 0) {
            LedgerRow(title: "Sync", sub: says.sub, value: says.value, valueNeedsFix: says.needsFix, open: syncOpen,
                      id: "sync", valueID: "sync-value", first: true, expandedValue: syncOpen ? "expanded" : "collapsed") {
                if !syncOpen { closeHistory(); closeRecent() }
                syncOpen.toggle()
            }
            if syncOpen { syncPanel(sync, state: state) }
        }
    }

    /// Two ruled rows, Server and Last sync. The key arrives by URL scheme, so there is no key row (native-key-via-url-scheme).
    private func syncPanel(_ sync: SyncClient, state: SyncServerState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let photoSync = sync.photoSync { PhotoSyncBar(sync: photoSync, sending: photos?.pushing ?? true) }
            if let line = photos?.run.message { PhotoMessage(text: line) }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 4) {
                partRow("Server", state.text, id: "sync-server")
                partRow("Last sync", SyncPanel.lastSyncText(sync.lastSyncAt, locale: .current, timeZone: .current), id: "sync-last")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4).padding(.horizontal, 8).padding(.bottom, 12)
        .overlay(alignment: .top) { Rule() }
    }

    private func partRow(_ label: String, _ value: String, id: String) -> some View {
        GridRow(alignment: .firstTextBaseline) {
            // The labels are Cochin: the web's cellLab sets no font and inherits the page's.
            Text(label).textCase(.uppercase).font(.cochin(10, relativeTo: .caption2)).tracking(1.6)
                .foregroundStyle(paint(.partLabel)).lineLimit(1).fixedSize()
            Text(value).font(.mono(11, relativeTo: .caption)).lineSpacing(5)
                .foregroundStyle(paint(.partValue)).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(id)
        }
    }

    // MARK: Backup

    private func backup(first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LedgerRow(title: "Backup", id: "backup", first: first) {
                do {
                    guard let store else { throw CocoaError(.fileNoSuchFile) }
                    let file = try store.backup()
                    let url = FileManager.default.temporaryDirectory.appending(path: file.name)
                    try file.data.write(to: url, options: .atomic)
                    failure = nil
                    shared = SharedFile(url: url)
                } catch {
                    failure = "Could not make the backup. \(error.localizedDescription)"
                }
            }
            if let failure { ErrorBox(text: failure).padding(8) }
        }
    }

    // MARK: History

    private func history(_ model: VersionsModel, first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LedgerRow(title: "History", value: "Saved versions", open: historyOpen, id: "history", first: first,
                      expandedValue: historyOpen ? "expanded" : "collapsed") {
                if historyOpen { closeHistory() } else {
                    syncOpen = false
                    closeRecent()
                    historyOpen = true
                    model.refresh()
                }
            }
            if historyOpen {
                VStack(alignment: .leading, spacing: 0) {
                    if let listError = model.listError {
                        ErrorBox(text: listError).padding(.vertical, 8)
                    } else if model.rows.isEmpty {
                        Text("No versions saved on this device yet.").font(.mono(11, relativeTo: .caption))
                            .foregroundStyle(paint(.partValue)).padding(.vertical, 8)
                    }
                    ForEach(model.rows) { row in versionRow(row, model) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4).padding(.horizontal, 8).padding(.bottom, 12)
                .overlay(alignment: .top) { Rule() }
            }
        }
        .onAppear { if historyOpen { model.refresh() } }
    }

    private func versionRow(_ row: VersionRow, _ model: VersionsModel) -> some View {
        let open = openRow == row.id
        let when = Date(timeIntervalSince1970: row.at / 1000).formatted(date: .abbreviated, time: .shortened)
        return VStack(alignment: .leading, spacing: 8) {
            // One line: time, label, then the figure at the right (src/app.jsx verRow). The texts are the elements,
            // and the row's hit region is a button behind them.
            // At an accessibility size the three stack, so the label wraps instead of being cut to a letter.
            let stacked = typeSize.isAccessibilitySize
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout {
                Text(when).font(.mono(11, relativeTo: .caption)).foregroundStyle(paint(.versionWhen)).lineLimit(stacked ? nil : 1).layoutPriority(1)
                    .accessibilityIdentifier("version-when:\(row.id)")
                Text(row.label).font(.cochin(14, relativeTo: .body))
                    .foregroundStyle(paint(row.isMilestone ? .versionLabel : .versionLabelSoft)).lineLimit(stacked ? nil : 1)
                    .accessibilityIdentifier("version-label:\(row.id)")
                if !stacked { Spacer(minLength: 0) }
                Text(row.counts).font(.mono(10.5, relativeTo: .caption2)).foregroundStyle(paint(.versionFigure)).lineLimit(stacked ? nil : 1).layoutPriority(1)
                    .accessibilityIdentifier("version-figure:\(row.id)")
            }
            .frame(maxWidth: .infinity, minHeight: 45, alignment: .leading)
            .allowsHitTesting(false)
            .background {
                Button {
                    if open { openRow = nil } else { openRow = row.id }
                    model.cancelAsk()
                } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(row.label), \(when), \(row.counts)")
                    .accessibilityValue(open ? "expanded" : "collapsed")
            }
            if open {
                let armed: String? = {
                    if case .restore(let id, let cards) = model.ask, id == row.id { return VersionNotice.restoreAsk(cards: cards) }
                    return nil
                }()
                AskRow(kind: .restore, title: "Restore This Version", ask: armed, id: "restore", cancelID: "restore-cancel",
                       press: { Task { await changing { model.pressRestore(row.id) } } }, cancel: { model.cancelAsk() })
                if let e = model.error, e.site == .version(row.id) {
                    ErrorBox(text: e.message).accessibilityIdentifier("version-error")
                }
            }
        }
        .padding(.top, 8)
        .overlay(alignment: .top) { Rule() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(row.label), \(when), \(row.counts)")
        .accessibilityValue(open ? "expanded" : "collapsed")
        .accessibilityIdentifier("version:\(row.id)")
    }

    // MARK: Reset

    private func resetBox(_ model: VersionsModel) -> some View {
        let armed: String? = {
            if case .reset(let cards) = model.ask { return VersionNotice.resetAsk(cards: cards) }
            return nil
        }()
        return VStack(alignment: .leading, spacing: 0) {
            AskRow(kind: .reset, title: "Reset", ask: armed, id: "reset", cancelID: "reset-cancel",
                   press: { Task { await changing { model.pressReset() } } }, cancel: { model.cancelAsk() })
            if let e = model.error, e.site == .reset {
                ErrorBox(text: e.message).padding(8).accessibilityIdentifier("reset-error")
            }
        }
        .modifier(LedgerCard())
    }

    /// Runs a press; if it changed the ledger, every other view reads it again.
    private func changing(_ press: () -> Void) async {
        let before = store?.generation
        press()
        if store?.generation != before { await onLedgerChange() }
    }
}

/// The web's `.mdl-lcard`: the raised parchment, a 1pt line border, radius 8, clipped.
struct LedgerCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(paint(.cardSurface))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(.cardBorder), lineWidth: 1))
    }
}

private struct Rule: View {
    var body: some View { Rectangle().fill(paint(.rowRule)).frame(height: 1) }
}

/// The web's error box: red on redSoft, Cochin 13.5.
private struct ErrorBox: View {
    let text: String
    var body: some View {
        Text(text).font(.cochin(13.5, relativeTo: .footnote)).lineSpacing(2).foregroundStyle(paint(.errorText))
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(paint(.errorFill), in: RoundedRectangle(cornerRadius: 4))
    }
}

/// One row of a group card or of the Filters popover (src/app.jsx LedgerRow): a Cochin title with an optional sub line, a
/// mono value or a system switch at the right and a "›" on a row that opens something. The texts are drawn over a button that
/// holds the hit region, so the value is an element of its own (the Sync value reads On, Set up or Check). The rule sits on
/// top of every row but the first. With no action the row is a plain heading.
struct LedgerRow: View {
    let title: String
    var sub: String?
    var value: String?
    var valueNeedsFix = false
    /// The value of a choice that is off, in the soft ink.
    var valueSoft = false
    /// nil for an action row, which has no "›"; else whether the row is open.
    var open: Bool?
    let id: String
    var valueID: String?
    var first = false
    /// The web's `.mdl-big`: a taller row whose value is a large Cochin figure.
    var big = false
    var expandedValue: String?
    /// For a one-tap choice such as Showing: whether it is on, spoken as selected (the web's aria-pressed).
    var pressed: Bool?
    /// The button's spoken name, when it is not the title.
    var label: String?
    /// For a setting that turns on or off: the switch the row draws. The row is then one switch to VoiceOver.
    var isOn: Binding<Bool>?
    var action: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var typeSize

    /// At an accessibility size the value stacks under the title, as the History rows do, so it gets the whole row width
    /// and wraps only at a space. Beside the title it was left a few letters and broke inside a word ("Unreceiv" / "ed").
    private var stacked: Bool { typeSize.isAccessibilitySize }

    private func valueText(_ value: String) -> some View {
        Text(value).font(big ? .cochin(44, relativeTo: .largeTitle) : .mono(14, relativeTo: .callout))
            .multilineTextAlignment(stacked ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: stacked)
            .foregroundStyle(big ? Parchment.ink : valueSoft ? Parchment.inkSoft : paint(valueNeedsFix ? .rowValueAdvisory : .rowValue))
            .accessibilityIdentifier(valueID ?? "\(id)-value")
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.cochin(20, relativeTo: .title3)).lineSpacing(3).foregroundStyle(paint(.rowTitle))
                    .accessibilityHidden(action != nil)  // the button says it
                    .accessibilityAddTraits(action == nil ? .isHeader : [])
                if let sub { Text(sub).font(.cochin(13.5, relativeTo: .footnote)).foregroundStyle(paint(.rowSub)) }
                if stacked, let value { valueText(value) }
            }
            Spacer(minLength: 0)
            if !stacked, let value { valueText(value) }
            if let open {
                Text("\u{203A}").font(.cochin(22, relativeTo: .title3)).foregroundStyle(paint(.disclosure))
                    .rotationEffect(.degrees(open ? 90 : 0)).accessibilityHidden(true)
            }
            if let isOn { Toggle(title, isOn: isOn).labelsHidden().tint(Parchment.accent) }
        }
        .padding(.vertical, big ? 12 : 8).padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: big ? 88 : 52, alignment: .leading)
        .allowsHitTesting(action == nil)
        .background {
            if let action {
                Button(action: action) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label ?? title)
                    .accessibilityValue(expandedValue ?? (label == nil ? value ?? "" : ""))
                    .accessibilityAddTraits(pressed == true ? .isSelected : [])
                    .accessibilityIdentifier(id)
            }
        }
        .overlay(alignment: .top) { if !first { Rule() } }
        .modifier(OneSwitch(title: title, hint: sub ?? "", id: id, isOn: isOn))
    }
}

/// A switch row read as one switch: the title is its label, the sub line its hint. The row's tap turns the switch, which
/// takes no touch of its own, so the row gives the selection haptic. A row with no switch is left as it is.
private struct OneSwitch: ViewModifier {
    let title: String
    let hint: String
    let id: String
    let isOn: Binding<Bool>?

    @ViewBuilder func body(content: Content) -> some View {
        if let isOn {
            content
                .sensoryFeedback(.selection, trigger: isOn.wrappedValue)
                .accessibilityRepresentation { Toggle(title, isOn: isOn).accessibilityHint(hint).accessibilityIdentifier(id) }
        } else {
            content
        }
    }
}

/// A control that asks first. It arms in place; Cancel appears in a slot kept free all along, so a press
/// moves nothing (no-layout-shift-under-pointer). Reset fills its row with red once armed (armed-reset-takes-the-row).
/// Restore is a full-width bar on redSoft, as the web's flex: 1 button is. Each Cancel sits after its control.
struct AskRow: View {
    enum Kind { case reset, restore }
    let kind: Kind
    let title: String
    let ask: String?
    let id: String
    let cancelID: String
    let press: () -> Void
    let cancel: () -> Void
    private let cancelWidth: CGFloat = 80
    @Environment(\.dynamicTypeSize) private var typeSize

    private var armed: Bool { ask != nil }

    var body: some View {
        switch kind {
        case .reset: resetRow
        case .restore: restoreRow
        }
    }

    private func p(_ part: LedgerPaint.Part) -> Color { paint(part, armed: armed) }

    /// Reset: Cochin 20 red at rest, Cochin 15 bold card on a red fill once armed. The fill takes the label's cell;
    /// Cancel keeps its own cell with a rule on its left, so the label does not move.
    private var resetRow: some View {
        HStack(spacing: 0) {
            Button(action: press) {
                Text(ask ?? title).font(armed ? .cochin(15, relativeTo: .body).weight(.bold) : .cochin(20, relativeTo: .title3))
                    .lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(p(.resetText))
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .background(p(.resetFill))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ask ?? title)
            .accessibilityIdentifier(id)
            ZStack {
                if armed {
                    Button(action: cancel) {
                        Text("Cancel").font(.cochin(20, relativeTo: .title3)).foregroundStyle(paint(.cancelText))
                            .frame(width: cancelWidth, height: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(cancelID)
                    .takesFirstFocus(armed: true)
                    .overlay(alignment: .leading) { Rectangle().fill(paint(.rowRule)).frame(width: 1) }
                }
            }
            .frame(width: cancelWidth, height: 52)
        }
    }

    /// Restore: red on redSoft at rest; bold card on red once armed. Both are the shared mini button (ControlViews), in
    /// its 44pt hit frame. Cancel takes a slot after Restore that is kept free all along, so arming moves nothing
    /// (no-layout-shift-under-pointer). Restore is a bar across the rest of the row, as the web's flex:1 button is.
    private var restoreRow: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Button(action: press) {
                MiniLabel(title: ask ?? title, bold: armed, text: p(.restoreText), fill: p(.restoreFill), border: p(.restoreBorder), wide: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ask ?? title)
            .accessibilityIdentifier(id)
            // Cancel is always laid out, so its slot is as wide as its text at any type size, and unarmed it is
            // invisible and out of the accessibility tree.
            Button(action: cancel) { MiniLabel(title: "Cancel") }
                .buttonStyle(.plain)
                .accessibilityIdentifier(cancelID)
                .takesFirstFocus(armed: armed)
                .opacity(armed ? 1 : 0).allowsHitTesting(armed).accessibilityHidden(!armed)
                .frame(minWidth: stacked ? 0 : cancelWidth, alignment: .trailing)
        }
    }
}

struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
