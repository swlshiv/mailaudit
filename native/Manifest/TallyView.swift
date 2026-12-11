import ManifestKit
import SwiftUI

/// A token of shared/tokens.json as a colour, for a part of a Tally row.
private func paint(_ part: TallyRowPaint.Part, done: Bool = false) -> Color {
    TallyRowPaint.token(part, done: done).map(Parchment.color) ?? .clear
}

/// One row per product name (tally-pools-on-the-exact-name). A check-in swaps a glyph inside a
/// fixed 45pt frame and the row keeps its outstanding line mounted, so nothing moves
/// (no-layout-shift-under-pointer). The order is the model's frozen order.
struct TallyView: View {
    let model: TallyModel
    let masthead: MastheadModel
    let sync: SyncClient?
    let openSync: () -> Void
    @State private var text = ""
    /// True while the Find field holds the keys.
    @State private var finding = false
    @State private var filtersOpen = false
    /// Counts the typed searches whose first match is to be brought above the keys, as on Packages.
    @State private var raise = 0
    /// The last view-level refresh that failed, so the rows on screen are never silently stale.
    @State private var failure: String?
    @Environment(\.duoSpread) private var spread
    /// The name the open Duo's right page shows. nil until a row is tapped, which shows the first row (the mockup selects one at open).
    @State private var picked: String?

    private var pages: (left: CGRect, right: CGRect)? { spread.pages(for: .tally) }
    private var current: TallyRow? { pickedOrFirst(model.rows, picked: picked, id: \.name) }
    /// The room the find row covers at the foot of the one-page list; the row is drawn over the list (FindPill.swift).
    private var pillRoom: CGFloat { pages == nil && model.hasItems ? FindPillMetrics.phoneRoom : 0 }
    /// How far above the open Duo's page foot the merge notice floats: just above the find row, so it covers neither the row nor the
    /// error bar below it. 0 with no row (no items) or on one page, where the notice is in the list.
    private var noticeLift: CGFloat { pages != nil && model.hasItems ? FindPillMetrics.duoTop : 0 }

    private var filters: FilterRows {
        let options = model.options
        return FilterRows(
            tab: .tally, options: options,
            count: options.activeFilterCount(on: .tally, stampedOn: false),
            unreceived: model.hideReceived,
            toggleShowing: { Task { await run { try await model.setHideReceived(!model.hideReceived) } } },
            sorts: TallySort.allCases.map { key in
                OptionCell(id: "filters-sort:\(key.rawValue)", label: key.label, on: model.sort == key) {
                    pick { try await model.setSort(key) }
                }
            },
            setRange: { filter in pick { try await model.setDateFilter(filter) } },
            bumpDays: { by in pick { try await model.bumpDays(by: by) } })
    }

    private func pick(_ choose: @escaping () async throws -> Void) {
        Task { await saveChoice(masthead: masthead) { await run(choose) ; return failure == nil } }
    }

    private func find(_ query: String) {
        Task {
            await run { try await model.setQuery(query) }
            await Task.yield()  // one turn, so the shorter list is laid out when the screen measures it
            if finding && !query.isEmpty && !model.rows.isEmpty { raise += 1 }
        }
    }

    var body: some View {
        Group {
            if let pages {
                // The mockup (pose 9) draws names with ratios on the left page, and the selected name, its totals and copies on the right.
                // The find row filters that list, so it sits on the left page, with its room under the list.
                DuoPages(pages: pages) {
                    list.overlay(alignment: .bottom) { errorBar }
                        .contentMargins(.bottom, model.hasItems ? FindPillMetrics.duoRoom : DuoBarMetrics.height, for: .scrollContent)
                } right: { detail }
            } else {
                list.overlay(alignment: .bottom) { errorBar }
            }
        }
        .findRow(show: model.hasItems, page: pages?.left, rows: filters, open: $filtersOpen, text: $text, holdsKeys: $finding)
        // A view made again over a model that holds a query shows it in the field.
        .onAppear { if text.isEmpty { text = model.query } }
        .onChange(of: text) { _, new in find(new) }
        .task { await run { try await model.viewOpened() } }  // another view may have checked something in
    }

    private var list: some View {
        MastheadScreen(masthead: masthead, tab: .tally, sync: sync, openSync: openSync, bottomRoom: pillRoom, noticeLift: noticeLift) {
            VStack(spacing: 0) {
                RaiseFirstMatch(token: raise, target: model.rows.first?.name ?? "")
                VStack(spacing: 12) {
                    ForEach(model.rows, id: \.name) { row in
                        TallyRowView(row: row, model: model, masthead: masthead,
                                     page: pages == nil ? .inline : .cell(selected: row.name == current?.name) { picked = row.name })
                    }
                    if model.rows.isEmpty { empty }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8 + pillRoom)
            }
        }
    }

    private var detail: some View {
        ScrollView {
            if let row = current { TallyRowView(row: row, model: model, masthead: masthead, page: .detail).padding(16) }
        }
        .id(current?.name)  // a new pick starts a fresh page: scroll and row state do not carry over
    }

    @ViewBuilder private var errorBar: some View {
        if let e = model.checkInError ?? failure {
            Text(e).font(.cochin(13, relativeTo: .footnote)).foregroundStyle(paint(.name)).padding(12).frame(maxWidth: .infinity)
                .background(paint(.surface))
                .overlay(alignment: .top) { Rectangle().fill(paint(.border)).frame(height: 1) }
                .accessibilityIdentifier("checkin-error")
                .padding(.bottom, pillRoom)  // above the row, which is drawn over the list's foot
        }
    }

    private func run(_ op: () async throws -> Void) async {
        do { try await op(); failure = nil } catch { failure = "Could not update the Tally. \(error.localizedDescription)" }
    }

    /// One sentence and one Clear control, only while a search is what empties the list.
    private var empty: some View {
        NoMatch(line: !model.query.isEmpty ? "No product matches this search."
                    : model.hideReceived && model.hasItems ? "Everything here has been checked in." : "Nothing to show.",
                id: "tally", color: paint(.meta), finding: finding, clear: model.query.isEmpty ? nil : { text = "" },
                drawsClear: false)  // the pill's clear control is the one way to clear an empty search here
    }
}

struct TallyRowView: View {
    /// Where the row is drawn. `.inline` is the one-page row that opens in place. On the open Duo the left page draws `.cell`,
    /// whose tap picks the name, and the right page draws `.detail`: the name, its totals and its copies, with no card around them.
    enum Page {
        case inline
        case cell(selected: Bool, pick: () -> Void)
        case detail
    }

    let row: TallyRow
    let model: TallyModel
    let masthead: MastheadModel
    var page = Page.inline
    @State private var open = false
    /// True while the armed Clear ask hangs below the bulk row, so the card draws above its neighbours.
    @State private var overhang = false

    private var done: Bool { row.got >= row.qty }
    private var isOpen: Bool { if case .inline = page { open } else { false } }
    private var selected: Bool { if case .cell(true, _) = page { true } else { false } }

    var body: some View {
        if case .detail = page { detail } else { card }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { if case let .cell(_, pick) = page { pick() } else { open.toggle() } } label: { header }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("tally-toggle:\(row.name)")
            if isOpen {
                across
                bulkRow
                VStack(alignment: .leading, spacing: 0) { copyLines }.clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The card clips its lines and its bar, not itself: the armed ask hangs below the bulk row and may reach past a
        // short card's edge (as on the Packages card).
        .overlay(alignment: .top) { bar.clipShape(UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8)) }
        // The shadow sits on the fill, not the card: a shadow on the card is drawn under every leaf view in it.
        .background(RoundedRectangle(cornerRadius: 8).fill(paint(.surface)).shadow(color: Parchment.shadow, radius: 2, y: 1))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(.border, done: done), lineWidth: 1))
        .pickedMark(selected)
        .zIndex(overhang ? 1 : 0)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tally-row:\(row.name)")
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.name).font(.cochin(20, relativeTo: .title2).weight(.bold)).foregroundStyle(paint(.name))
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 12).padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("tally-detail-title")
            across
            bulkRow
            copyLines
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Mark all received and Clear check-ins on every copy of the product, the ones a filter hides included. The Tally has no
    /// Stamp, so the row holds the two controls alone (native-bulk-check-in).
    private var bulkRow: some View {
        func run(_ act: @escaping () async throws -> Void) async {
            masthead.saving()
            do { try await act() } catch {}  // the model has put the reason in checkInError, which the screen shows
            await masthead.finished(failed: model.checkInError != nil)
        }
        return BulkRow(prefix: "tally-bulk", key: row.name, scope: "of \(row.name)", totalCopies: row.qty, canMark: row.got < row.qty,
                       copiesIn: row.got, undoOffered: model.bulkUndoName == row.name, undoCount: model.bulkUndoCount, overhang: $overhang,
                       mark: { await run { try await model.bulk(name: row.name, on: true) } },
                       undo: { await run { try await model.undoBulk() } },
                       clear: { await run { try await model.bulk(name: row.name, on: false) } })
    }

    private var across: some View {
        Text(row.acrossLine + (row.hiddenNote.map { " \u{00B7} \($0)" } ?? ""))
            .font(.mono(10.5, relativeTo: .caption)).foregroundStyle(paint(.across))
            .padding(.horizontal, 12).padding(.bottom, 4)
    }

    private var copyLines: some View {
        ForEach(row.copies, id: \.key) { copy in copyLine(copy) }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("\u{25B6}").font(.mono(10, relativeTo: .caption)).foregroundStyle(paint(.disclosure))
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(row.name).font(.cochin(15, relativeTo: .headline).weight(.bold)).foregroundStyle(paint(.name))
                    .multilineTextAlignment(.leading)
                // Counts first, then the sets, so a long set list is what is cut first (card-tally-row-counts-first).
                metaLine
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                Text(row.ratio).font(.mono(15, relativeTo: .headline).weight(.bold)).foregroundStyle(paint(.ratio, done: done))
                Text(row.rateLine).font(.mono(11.5, relativeTo: .caption)).foregroundStyle(paint(.rate))
                // Hidden once in, never removed: unmounting it would shorten the row under the thumb.
                Text(row.leftLine).font(.cochin(12, relativeTo: .caption).weight(.bold)).foregroundStyle(paint(.left))
                    .opacity(done ? 0 : 1).accessibilityHidden(done).accessibilityIdentifier("tally-left:\(row.name)")
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(12)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private var metaLine: some View {
        CutLine(text: row.meta, font: .mono(11, relativeTo: .caption), color: paint(.meta), fill: paint(.surface),
                identifier: "tally-meta:\(row.name)")
    }

    /// The 3pt bar on the card's top edge, out of flow: it mounts without moving a row. Gone at none in and at all in.
    /// It uses PackageCard's bar tokens, as step 3's card does.
    @ViewBuilder private var bar: some View {
        if let fraction = row.barFraction {
            paint(.barTrack, .open).frame(height: 3)
                .overlay(alignment: .leading) {
                    GeometryReader { g in paint(.barFill, .open).frame(width: g.size.width * fraction) }
                }
                .allowsHitTesting(false)
                // Hidden for the audit's hit-area check (see PackageRow.bar). The row's header, a button, speaks the ratio
                // as its text (got/qty), and the open row's Clear control speaks "N of M copies in" as its value.
                .accessibilityHidden(true)
        }
    }

    /// One copy the row counts, drawn by the item line Packages draws (one home): the seller is the title.
    private func copyLine(_ item: LedgerItem) -> some View {
        let got = min(item.qty, model.received[item.key] ?? 0)
        let meta = ((item.qty > 1 ? ["\u{00D7}\(item.qty)"] : []) + [item.date, item.set, item.finish, item.condition])
            .filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
        return ItemLine(
            state: LineState(got: got, qty: item.qty), name: item.name, title: item.seller, detail: meta, price: item.price,
            orderID: item.orderId, readout: model.readouts[item.key], checkInID: "tally-checkin:\(item.key)",
            copyID: "tally-copy:\(item.key)", key: item.key,
            onTap: {
                masthead.saving()
                await model.tap(key: item.key)  // a failure shows in model.checkInError
                await masthead.finished(failed: model.checkInError != nil)
            },
            onStep: { delta in
                masthead.saving()
                await model.step(key: item.key, by: delta)
                await masthead.finished(failed: model.checkInError != nil)
            })
    }
}
