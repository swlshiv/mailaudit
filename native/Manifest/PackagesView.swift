import ManifestKit
import SwiftUI

/// One card per order and seller (packages-group-by-order-seller), painted like the web card.
/// A check-in changes colour, a glyph and the pill's text inside fixed frames, and the bar sits
/// out of flow, so no row changes size (no-layout-shift-under-pointer, card-the-bar-is-out-of-flow).
struct PackagesView: View {
    let model: PackagesModel
    let masthead: MastheadModel
    let sync: SyncClient?
    let openSync: () -> Void
    /// The damaged-ledger line, in the content below the running-head slot like the advisory.
    let notice: String?
    /// Runs after a stamp write, so the other tabs read the new stamps.
    let onChange: () async throws -> Void
    /// Set only on two pages side by side: the control that opens Card in Hand (duo-card-in-hand).
    var openHand: (() -> Void)?
    /// True while Card in Hand is open over this tab. The open Duo's find row is not drawn then.
    var handOpen = false
    /// The last Find that failed, so the cards on screen are never silently stale.
    @State private var failure: String?
    /// The Find text, held here for both places of the pill and for the empty list's Clear search. The model's query follows
    /// it. It is not copied back as the query changes: the query lags the typing, and an earlier one would replace what was
    /// typed since.
    @State private var typed = ""
    /// True while the Find field holds the keys.
    @State private var finding = false
    @Environment(\.duoSpread) private var spread
    /// Counts the typed searches whose first match is to be brought above the keys; RaiseFirstMatch, inside the scroll, acts on it.
    @State private var raise = 0
    @State private var filtersOpen = false

    /// The two pages of an open Duo, else nil. Packages is one page on every posture, so it asks as Card in Hand, the screen
    /// that spreads over this tab.
    private var pages: (left: CGRect, right: CGRect)? { spread.pages(for: .cardInHand) }

    private func run(_ op: () async throws -> Void) async {
        do { try await op(); failure = nil } catch { failure = "Could not update the list. \(error.localizedDescription)" }
    }

    /// The room the find row covers at the foot of the one-page list; the row is drawn over the list (FindPill.swift).
    private var pillRoom: CGFloat { pages == nil && model.hasItems ? FindPillMetrics.phoneRoom : 0 }

    private func find(_ query: String) {
        Task {
            await run { try await model.setQuery(query) }
            // The masthead stands above the cards, so with the keys up the match sits under them: bring its first line up. One turn
            // later, so the shorter list has been laid out when the screen measures it. Only the Find field's own keys, and only a
            // list that holds a match (an empty one raises its Clear search instead).
            await Task.yield()
            if finding && !query.isEmpty && !model.rows.isEmpty { raise += 1 }
        }
    }

    private var filters: FilterRows {
        let options = model.options
        return FilterRows(
            tab: .packages, options: options,
            count: options.activeFilterCount(on: .packages, stampedOn: model.showStamped),
            unreceived: model.hideReceived,
            toggleShowing: { Task { await run { try await model.setHideReceived(!model.hideReceived) } } },
            sorts: options.packageSorts.map { key, label in
                OptionCell(id: "filters-sort:\(key.rawValue)", label: label, on: model.sort == key) {
                    pick { try await model.setSort(key) }
                }
            },
            setRange: { filter in pick { try await model.setDateFilter(filter) } },
            bumpDays: { by in pick { try await model.bumpDays(by: by) } },
            stamped: model.stampedCount == 0 ? nil : (model.stampedCount, model.showStamped, {
                Task { try? await model.toggleStamped() }  // a failed read is in model.checkInError, shown below
            }))
    }

    private func pick(_ choose: @escaping () async throws -> Void) {
        Task { await saveChoice(masthead: masthead) { await run(choose) ; return failure == nil } }
    }

    var body: some View {
        MastheadScreen(masthead: masthead, tab: .packages, sync: sync, openSync: openSync, bottomRoom: pillRoom) {
            VStack(spacing: 0) {
                RaiseFirstMatch(token: raise, target: model.rows.first?.gk ?? "")
                if let openHand {
                    HStack {
                        Spacer(minLength: 0)
                        Button(action: openHand) { MiniLabel(title: "Card in Hand") }.buttonStyle(.plain).accessibilityIdentifier("hand-open")
                    }
                    .padding(.horizontal, 16)
                }
                if let notice { Text(notice).font(.footnote).padding(8) }
                LazyVStack(spacing: 8) {
                    // A Mark all that completes its package drops the card under Unreceived, and its Undo with it: the shared notice
                    // takes the card's place. One whose Undo another write ended stays, inert, so the cards below do not move.
                    // Notices that share an index keep the cards' own order.
                    let notices = ((model.vacatedUndo.map { [(notice: $0, inert: false)] } ?? []) + model.lapsedUndos.map { (notice: $0, inert: true) })
                        .sorted { model.place(of: $0.notice.gk) < model.place(of: $1.notice.gk) }
                    ForEach(Array(model.rows.enumerated()), id: \.element.gk) { i, pkg in
                        ForEach(notices.filter { $0.notice.index == i }, id: \.notice.gk) { vacatedNotice($0.notice, inert: $0.inert) }
                        PackageRow(pkg: pkg, model: model, masthead: masthead, onChange: onChange)
                    }
                    ForEach(notices.filter { $0.notice.index >= model.rows.count }, id: \.notice.gk) { vacatedNotice($0.notice, inert: $0.inert) }
                    // Clear search empties the field, and the query follows it.
                    if let line = model.emptyLine {
                        NoMatch(line: line, id: "package", finding: finding, clear: model.query.isEmpty ? nil : { typed = "" })
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8 + pillRoom)
            }
        }
        .overlay(alignment: .bottom) {
            if let e = model.checkInError ?? failure {
                Text(e).font(.footnote).padding(12).frame(maxWidth: .infinity)
                    .background(.regularMaterial).accessibilityIdentifier("checkin-error")
                    .padding(.bottom, pillRoom)  // above the pill, which is drawn over the list's foot
            }
        }
        // The find row: on one page an overlay with its room as padding in the list, on two pages an overlay on the right page above the bar. There this
        // margin replaces DuoSystemBar's, because the nearer contentMargins of one placement overrides the farther one, so
        // the two never stack. With items it holds the bar and the row, also while Card in Hand is open and no row is
        // drawn. With no items it holds the bar alone.
        .contentMargins(.bottom, pages == nil ? 0 : (model.hasItems ? FindPillMetrics.duoRoom : DuoBarMetrics.height), for: .scrollContent)
        .findRow(show: model.hasItems && !handOpen, page: pages?.right, rows: filters, open: $filtersOpen,
                 text: $typed, holdsKeys: $finding)
        .environment(\.findRefocus, model.refocusRequest)  // outside the row's modifier, so the pill reads it
        // A view made again over a model that holds a query shows it in the field.
        .onAppear {
            if typed.isEmpty { typed = model.query }
            model.findHoldsKeys = finding
        }
        .onChange(of: finding) { _, now in model.findHoldsKeys = now }  // read by PackagesModel.requestRefocus
        .onChange(of: typed) { _, new in find(new) }
        .task { await run { try await model.viewOpened() } }  // a view change ends the sticky lines, as on the web
    }

    private func vacatedNotice(_ v: PackagesModel.VacatedUndo, inert: Bool) -> some View {
        UndoNoticeBar(line: v.line, undoID: "bulk-vacated-undo:\(v.gk)",
                      undo: { await bulkWrite(masthead: masthead, onChange: onChange) { try await model.undoBulk() } },
                      dismiss: { model.dismissVacated(gk: v.gk) }, inert: inert)
    }
}

/// Scrolls the first match above the keys each time `token` changes. A view of its own inside the scroll: the scroll's environment
/// reaches only the content (MastheadScreen), not the screen that holds the query.
struct RaiseFirstMatch: View {
    let token: Int
    let target: String
    @Environment(\.scrollToUpper) private var scrollToUpper

    var body: some View {
        Color.clear.frame(height: 0).accessibilityHidden(true)
            .onChange(of: token) { scrollToUpper(target) }
    }
}

/// The web's empty list (src/app.jsx, "No cards match that search."): the model's sentence, and one Clear search only while
/// a search is what empties it, in the list. The masthead stands above it, so on a short screen it can land under the keys.
/// Under a search, while the Find field holds them, it asks the screen to put it above them: when it appears, when the
/// search starts and when they arrive. Another field's keys move nothing.
struct NoMatch: View {
    let line: String
    /// "package" or "tally": the prefix of the row's and the Clear control's ids.
    let id: String
    var color = Parchment.inkSoft
    let finding: Bool
    /// nil with no search: nothing to clear, and the screen is not moved.
    let clear: (() -> Void)?
    /// False where the list draws no Clear search of its own. The empty list is still raised above the keys.
    var drawsClear = true
    @Environment(\.scrollTo) private var scrollTo
    private var row: String { "\(id)-no-match" }

    private func raiseAboveKeys() { if finding, clear != nil { scrollTo(row) } }

    var body: some View {
        VStack(spacing: 8) {
            Text(line)
                .font(.cochin(14, relativeTo: .body)).foregroundStyle(color).multilineTextAlignment(.center)
            if let clear, drawsClear {
                Button(action: clear) { MiniLabel(title: "Clear Search", vertical: 4, horizontal: 8) }
                    .accessibilityLabel("Clear Search")
                    .accessibilityIdentifier("\(id)-clear")
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 32).padding(.horizontal, 8)
        .id(row)
        // One turn later, so the shorter list has been laid out when the screen measures it.
        .task(id: clear != nil) {
            await Task.yield()
            raiseAboveKeys()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in raiseAboveKeys() }
    }
}

struct PackageRow: View {
    let pkg: Package
    let model: PackagesModel
    let masthead: MastheadModel
    let onChange: () async throws -> Void
    /// True while the armed stamp ask shows. It hangs below the editor row and, at large text, past the card's edge, so
    /// the card then draws above its neighbours.
    @State private var overhang = false
    /// The same for the armed Clear ask under the bulk row.
    @State private var bulkOverhang = false

    private var open: Bool { model.isOpen(pkg.gk) }

    private func state(_ item: LedgerItem) -> LineState { LineState(got: model.received[item.key] ?? 0, qty: item.qty) }
    private var packageState: LineState { pkg.items.allSatisfy { state($0) == .done } ? .done : .open }
    private var totalQty: Int { pkg.items.reduce(0) { $0 + $1.qty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            StampSection(pkg: pkg, model: model, masthead: masthead, surface: paint(.surface, packageState),
                         showsButton: open, overhang: $overhang, onChange: onChange)
            if open {
                bulkRow
                lines
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The shadow sits on the fill, not the card: a shadow on the card would be drawn under every leaf view in it.
        .background(RoundedRectangle(cornerRadius: 8).fill(paint(.surface, packageState))
            .shadow(color: Parchment.shadow, radius: 1, y: 1))
        .overlay(alignment: .top) { bar.clipShape(UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8)) }
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(.border, packageState), lineWidth: 1))
        .zIndex(overhang || bulkOverhang ? 1 : 0)
        .onChange(of: open) { bulkOverhang = false }  // a closed card drops its bulk row, armed ask and all
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("package-row:\(pkg.gk)")
    }

    /// Mark all received and Clear check-ins, in a row of their own under the Stamp slot (native-bulk-check-in). Each press is a
    /// write as a stamp is: the slot says saving, the figures follow, then the other tabs read the new counts.
    private var bulkRow: some View {
        BulkRow(prefix: "bulk", key: pkg.gk, scope: "from \(pkg.seller)", totalCopies: totalQty, canMark: packageState != .done,
                copiesIn: figures.got, undoOffered: model.bulkUndoGk == pkg.gk, undoCount: model.bulkUndoCount, overhang: $bulkOverhang,
                mark: { await write { try await model.bulk(gk: pkg.gk, on: true) } },
                undo: { await write { try await model.undoBulk() } },
                clear: { await write { try await model.bulk(gk: pkg.gk, on: false) } })
    }

    private func write(_ act: () async throws -> Void) async {
        await bulkWrite(masthead: masthead, onChange: onChange, act)
    }

    /// The item lines, clipped to the card's bottom corners because their fills are square. The card clips nothing
    /// else, so the armed stamp ask can hang past its edge.
    private var lines: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(pkg.items, id: \.key) { item in
                ItemLine(
                    state: state(item), name: item.name, title: item.name, detail: model.details[item.key] ?? "",
                    price: item.price, readout: model.readouts[item.key], checkInValue: model.labels[item.key] ?? "",
                    checkInID: "checkin:\(item.key)", key: item.key,
                    onTap: {
                        masthead.saving()
                        await model.tap(key: item.key)  // a failure shows in model.checkInError
                        await masthead.finished(failed: model.checkInError != nil)
                    },
                    onStep: { delta in
                        masthead.saving()
                        await model.step(key: item.key, by: delta)  // a failure shows in model.checkInError
                        await masthead.finished(failed: model.checkInError != nil)
                    },
                    rowTap: true)
            }
            revealFooter
        }
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8))
    }

    /// The way out of a search (src/app.jsx PackageCard; search-filters-inside-package): how many lines Find took, and the
    /// whole order. Below the rows and outside the tap area of any of them. It is 44pt tall; the web's is 34.
    @ViewBuilder private var revealFooter: some View {
        let revealed = model.revealed.contains(pkg.gk)
        if pkg.hiddenByFilters > 0 || revealed {
            let n = pkg.hiddenByFilters
            let verb = Text(revealed ? "Back to Matches" : "Show All").underline()
            Button { Task { await model.toggleReveal(pkg.gk) } } label: {
                Text(revealed ? "Showing the whole order \(verb)" : "+\(n) more line\(n == 1 ? "" : "s") in this order \(verb)")
                    .font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(Parchment.line).frame(height: 1) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(revealed ? "expanded" : "collapsed")
            .accessibilityIdentifier("reveal:\(pkg.gk)")
        }
    }

    /// The chevron's 44pt column, then the text (src/app.jsx PackageCard). A tap on the header opens or closes the card,
    /// except on the order link, which takes its own tap (order-id-button-stops-propagate). A tap gesture, not a button
    /// around the header: a button would swallow the link and the text selection.
    private var header: some View {
        HStack(alignment: .top, spacing: 0) {
            chevron
            VStack(alignment: .leading, spacing: 0) {
                // As on the web: seller and date share a column, the status slot sits at the trailing edge.
                // The slot has a fixed size, so a long seller truncates in the column and a check-in moves nothing.
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(pkg.seller).font(.cochin(15).weight(.bold)).foregroundStyle(paint(.seller, packageState))
                            .lineLimit(1).truncationMode(.tail).minimumScaleFactor(0.5)  // measured: with no scale the audit calls a short seller "Text clipped", at 0.9 still "Alpha Cards"
                            .textSelection(.enabled)  // owner ruling 2026-10-21: the header text is selectable, seller included
                            .contentShape(Rectangle())  // measured: without it, the selectable date below takes the seller's long press
                        dateLine
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    statusSlot
                }
                if let url = model.orderLinks[pkg.gk] {
                    HStack(spacing: 0) {
                        Link(destination: url) {
                            Text(pkg.orderId).font(.mono(11)).underline()
                                .foregroundStyle(paint(.orderId, packageState))
                                .frame(minWidth: 45, minHeight: 45, alignment: .leading)  // 45: layout rounding read a 44pt frame as 43.99999
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Order \(pkg.orderId) on TCGplayer")
                        .accessibilityIdentifier("order-link:\(pkg.gk)")
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 12)
        }
        .padding(.top, 12)
        .contentShape(Rectangle())
        .onTapGesture { model.toggleOpen(pkg.gk) }
    }

    /// The control VoiceOver reads. It turns over 200ms; the rows come and go at once (native-motion-unbuilt).
    private var chevron: some View {
        Button { model.toggleOpen(pkg.gk) } label: {
            Image(systemName: "arrowtriangle.right.fill").font(.system(size: 10)).foregroundStyle(Parchment.inkSoft)
                .rotationEffect(.degrees(open ? 90 : 0))
                .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.2), value: open)
                .padding(.top, 4)  // 16pt under the card's top, as the web's
                .frame(width: 44, height: 44, alignment: .top)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(open ? "Collapse" : "Expand") \(pkg.seller), order \(pkg.orderId)")
    }

    /// One line, cut with an ellipsis, as the web's. The hidden glyphs hold its height, so the line keeps it when the
    /// warning goes: the warning sign can come from a taller font (no-layout-shift-under-pointer).
    private var dateLine: some View {
        ZStack(alignment: .leading) {
            Text("\u{26A0}\u{FE0E}\u{25CF}\u{25CB}").font(.mono(11).weight(.bold)).hidden().accessibilityHidden(true)
            model.dateRuns(pkg).reduce(Text("")) { line, run in
                let part = Text(run.text).foregroundStyle(run.token.map(Parchment.color) ?? paint(.orderId, packageState))
                return Text("\(line)\(run.bold ? part.bold() : part)")
            }
            .font(.mono(11)).lineLimit(1).textSelection(.enabled)
            .contentShape(Rectangle())  // keeps its long press off the seller line above
            .accessibilityLabel("Ordered \(model.dateText(pkg.gk))")  // a bare date failed the Dynamic Type audit
            .accessibilityIdentifier("card-date:\(pkg.gk)")
        }
    }

    /// The pill, or the RECEIVED stamp once nothing is owed. An invisible widest pill sets the
    /// slot's size and the live one is drawn over it, so a check-in never changes the layout.
    private var statusSlot: some View {
        Text("99 left \u{00B7} refunded").font(.cochin(12.5).weight(.bold))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .frame(minHeight: 28)
            .hidden()
            // The slot is an element of its own, sized by the invisible pill. An accessibility container
            // would take the union of its visible children, so the pill and the stamp would give it two frames.
            .background {
                Color.clear.accessibilityElement().accessibilityLabel("Order status")
                    .accessibilityValue(status.accessibilityValue)
                    .accessibilityIdentifier("card-slot:\(pkg.gk)")
            }
            .overlay(alignment: .trailing) {
                switch status {
                case .pill(let pill):
                    Text(pill).font(.cochin(12.5).weight(.bold)).foregroundStyle(paint(.pillText, .open))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(paint(.pillFill, .open)))
                        .fixedSize()
                        .accessibilityIdentifier("card-pill:\(pkg.gk)")
                case .refunded(let pill):
                    Text(pill).font(.cochin(12.5).weight(.bold)).foregroundStyle(paint(.refundPillText, .open))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(paint(.refundPillFill, .open)))
                        .fixedSize()
                        .accessibilityIdentifier("card-pill:\(pkg.gk)")
                case .received:
                    // .caption, as the stamp band: scaled with .body, a 10.5pt face holds one size across two text sizes.
                    Text("RECEIVED").font(.mono(10.5, relativeTo: .caption).weight(.bold)).tracking(1).foregroundStyle(paint(.border, .done))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(paint(.border, .done), lineWidth: 2))
                        .rotationEffect(.degrees(-4))
                        .fixedSize()
                case .blank:
                    EmptyView()
                }
            }
    }

    private var status: PackageCard.Status { PackageCard.Status(done: packageState == .done, pill: figures.pill, refundPill: figures.refundPill) }

    /// The card's pill, bar and copies in, over the lines it shows.
    private var figures: PackagesModel.CardFigures { model.figures(pkg.gk) }

    /// The thin bar on the card's top edge, out of flow: it mounts without moving a row.
    @ViewBuilder private var bar: some View {
        if let fraction = figures.bar {
            paint(.barTrack, .open).frame(height: 3)
                .overlay(alignment: .leading) {
                    GeometryReader { g in paint(.barFill, .open).frame(width: g.size.width * fraction) }
                }
                .allowsHitTesting(false)
                // The audit reads a 3pt element with a label as a control with a hit area too small. The fact it draws, copies
                // in of copies held, is spoken by the Clear control's value (BulkRow), which shows while any copy is in.
                .accessibilityHidden(true)
        }
    }
}

/// A bulk write as the masthead shows it: saving, the write, the other tabs' read of the new counts, then finished (as a
/// stamp write does). The card's Mark all, Clear and Undo and the vacated notice's Undo run through it.
@MainActor private func bulkWrite(masthead: MastheadModel, onChange: () async throws -> Void, _ act: () async throws -> Void) async {
    masthead.saving()
    var landed = true
    do { try await act() } catch { landed = false }  // the model has put the reason in checkInError, which the screen shows
    var refreshed = true
    do { try await onChange() } catch { refreshed = false }  // a failed Tally or Orphaned read would leave them counting the old check-ins
    await masthead.finished(failed: !landed || !refreshed)
}
