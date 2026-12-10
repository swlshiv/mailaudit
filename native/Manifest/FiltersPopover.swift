import ManifestKit
import SwiftUI
import UIKit

/// What the Filters popover shows and does on one tab. Packages and Tally each build one from their model.
struct FilterRows {
    let tab: ListTab
    let options: ViewOptions
    /// The filters off their default, for the button's label and dot.
    let count: Int
    let unreceived: Bool
    let toggleShowing: () -> Void
    let sorts: [OptionCell]
    let setRange: (DateFilter) -> Void
    let bumpDays: (Int) -> Void
    /// Packages only, and only while a package is stamped.
    var stamped: (count: Int, on: Bool, toggle: () -> Void)?
}

/// A choice of view that is saved with the ledger: the masthead's slot says saving, the list is read again, then the
/// figures follow the new range, as the web's save of it does. `choose` returns whether it landed.
@MainActor func saveChoice(masthead: MastheadModel, _ choose: () async -> Bool) async {
    masthead.saving()
    let landed = await choose()
    await masthead.finished(failed: !landed)
}

/// The Filters button, left of the Find pill (src/app.jsx `.mdl-fbtn`, `.mdl-dot`). Opaque paper, as the pill is: list text
/// under a translucent one shows through and fails the contrast audit.
struct FiltersButton: View {
    let count: Int
    let open: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "line.3.horizontal.decrease").font(.system(size: 18))
                .foregroundStyle(open ? Parchment.accent : Parchment.inkSoft)
                .frame(width: FindPillMetrics.height, height: FindPillMetrics.height)
                .background(Circle().fill(open ? Parchment.card : Parchment.paper))
                .overlay(Circle().strokeBorder(open ? Parchment.accent : Parchment.line, lineWidth: 1))
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        // A filled shape, so it stays in Increase Contrast. The paper ring parts it from the button's edge.
                        Circle().fill(Parchment.accent).frame(width: 10, height: 10)
                            .padding(2).background(Circle().fill(Parchment.paper))
                            .padding(4)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 0 ? "Filters, \(count) on" : "Filters")
        .accessibilityValue(open ? "expanded" : "collapsed")
        .accessibilityShowsLargeContentViewer { Label("Filters", systemImage: "line.3.horizontal.decrease") }
        .accessibilityIdentifier("filters-button")
    }
}

/// The Filters popover (src/app.jsx `.mdl-pop`; ledger-tab-holds-options): a paper card above the find row with a tail on the
/// button, no scrim and no Done. The app draws it, not SwiftUI `.popover`, so that on the open Duo it stays on one page. Taller
/// than `room`, its body scrolls under the fixed heading.
struct FiltersPopover: View {
    let rows: FilterRows
    let room: CGFloat
    let close: () -> Void
    @Binding var exactOpen: Bool
    @State private var content: CGFloat = 0
    @State private var scrolled = false
    @State private var openDate: DateEnd?
    @State private var steps = 0
    @FocusState private var typingDays: Bool

    private enum DateEnd: String { case from, to }
    private static let heading: CGFloat = 44
    private static let daysRow = "filters-days-row"

    private var options: ViewOptions { rows.options }
    private var filter: DateFilter { options.dateFilter }
    /// The scrolling body's height: the card's, up to the room under the heading.
    private var height: CGFloat { max(0, min(content, room - Self.heading)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Filters").font(.cochin(20, relativeTo: .title3)).foregroundStyle(Parchment.ink)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: Self.heading, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Parchment.line).frame(height: 1).opacity(scrolled ? 1 : 0) }
                .contentShape(Rectangle())
                .onTapGesture { typingDays = false }
                .accessibilityAddTraits(.isHeader)
            ScrollViewReader { proxy in
                ScrollView {
                    card.padding(.horizontal, 8).padding(.bottom, 8)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { content = $0 }
                }
                .frame(height: height)
                // The page's margin for its bar and pill would otherwise reach this body and leave blank paper under the card.
                .contentMargins(.bottom, 0, for: .scrollContent)
                .scrollBounceBehavior(.basedOnSize)
                .onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y > 0.5 }) { scrolled = $1 }
                // The keys take room from the card: keep the day box in sight, once the body has its new height.
                .onChange(of: height) { _, _ in
                    guard typingDays else { return }
                    DispatchQueue.main.async { withAnimation { proxy.scrollTo(Self.daysRow, anchor: .bottom) } }
                }
            }
        }
        .background(Parchment.paper)
        // A tap on the card, off every control, puts the number pad away: it has no Return key. The gesture is on only while
        // the pad is up, or it would take the calendar's taps.
        .gesture(TapGesture().onEnded { typingDays = false }, including: typingDays ? .all : .subviews)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Parchment.color("edge"), lineWidth: 1))
        .shadow(color: Parchment.shadow, radius: 12, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filters")
        .accessibilityIdentifier("filters-popover")
        .accessibilityAction(.escape, close)
    }

    /// Showing, Sorted by, Orders from, Stamped, in the web's order.
    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            LedgerRow(title: "Showing", value: rows.unreceived ? "\u{25CF} Unreceived" : "\u{25CB} Everything",
                      id: "filters-showing", valueID: "filters-showing-value", first: true, pressed: rows.unreceived) {
                typingDays = false
                rows.toggleShowing()
            }
            .modifier(PopoverRow(id: "filters-row-showing"))
            VStack(alignment: .leading, spacing: 0) {
                LedgerRow(title: "Sorted by", id: "filters-sorted-head")
                OptionPanel(columns: 2, cells: rows.sorts.map(dismissing))
            }
            .modifier(PopoverRow(id: "filters-row-sorted"))
            VStack(alignment: .leading, spacing: 0) {
                LedgerRow(title: "Orders from", sub: linesLine, id: "filters-orders-head")
                OptionPanel(columns: 4, cells: ranges) {
                    if filter.preset == .days { daysWell }
                    if filter.preset == .custom { monthPicker }
                }
            }
            .modifier(PopoverRow(id: "filters-row-orders"))
            if let stamped = rows.stamped {
                let value = "\(stamped.on ? "\u{25CF}" : "\u{25CB}") \(stamped.count)"
                LedgerRow(title: "Stamped", sub: "Only stamped packages", value: value, valueSoft: !stamped.on,
                          id: "filters-stamped", pressed: stamped.on, label: value) {
                    typingDays = false
                    stamped.toggle()
                }
                .modifier(PopoverRow(id: "filters-row-stamped"))
            }
        }
        .modifier(LedgerCard())
    }

    private var linesLine: String {
        let (n, out) = (options.lineCount, options.outsideCount)
        return "\(n) line\(n == 1 ? "" : "s")" + (out > 0 ? " \u{00B7} \(out) outside" : "")
    }

    private func dismissing(_ cell: OptionCell) -> OptionCell {
        OptionCell(id: cell.id, label: cell.label, on: cell.on) {
            typingDays = false
            cell.action()
        }
    }

    private var ranges: [OptionCell] {
        let ids: [RangePreset: String] = [.all: "all", .d30: "30", .d45: "45", .d60: "60", .d90: "90", .days: "last", .custom: "month"]
        return options.rangePresets.map { preset, label in
            dismissing(OptionCell(id: "filters-range:\(ids[preset] ?? "")", label: label, on: filter.preset == preset) {
                var next = filter
                next.preset = preset
                rows.setRange(next)
            })
        }
    }

    private func smallLabel(_ text: String) -> some View {
        Text(text).textCase(.uppercase).font(.cochin(11, relativeTo: .caption2)).tracking(1.76)
            .foregroundStyle(Parchment.inkSoft).lineLimit(1).fixedSize()
    }

    // MARK: Last

    private var daysWell: some View {
        HStack(spacing: 8) {
            smallLabel("Last")
            HStack(spacing: 0) {
                dayStep("\u{2212}", "Fewer days", -1)
                DaysField(saved: filter.days ?? "", focus: $typingDays) { text in
                    var next = filter
                    next.days = text
                    rows.setRange(next)
                }
                .overlay(alignment: .leading) { Rectangle().fill(Parchment.line).frame(width: 1) }
                .overlay(alignment: .trailing) { Rectangle().fill(Parchment.line).frame(width: 1) }
                dayStep("+", "More days", 1)
            }
            .background(Parchment.card)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(typingDays ? Parchment.accent : Parchment.line, lineWidth: typingDays ? 2 : 1))
            smallLabel("days")
        }
        .sensoryFeedback(.selection, trigger: steps)
        .id(Self.daysRow)
    }

    private func dayStep(_ glyph: String, _ label: String, _ by: Int) -> some View {
        Button {
            typingDays = false
            steps += 1
            rows.bumpDays(by)
        } label: {
            Text(glyph).font(.mono(15, relativeTo: .body)).foregroundStyle(Parchment.ink)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: By month and Exact dates

    private var monthPicker: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                smallLabel("Month")
                Rectangle().fill(Parchment.line).frame(height: 1)
            }
            .padding(.top, 4).padding(.bottom, 8)
            Wrap(column: 4, row: 4) {
                ForEach(options.months, id: \.key) { month in
                    let on = options.monthKey == month.key
                    Button {
                        typingDays = false
                        rows.setRange(filter.picking(month))
                    } label: {
                        Text(month.label).font(.mono(11.5, relativeTo: .caption)).lineLimit(1)
                            .foregroundStyle(on ? Parchment.card : Parchment.ink)
                            .padding(.horizontal, 8)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(on ? Parchment.accent : Parchment.card)
                            .overlay(Rectangle().strokeBorder(on ? Parchment.accent : Parchment.line, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("filters-month:\(month.key)")
                }
            }
            Button {
                exactOpen.toggle()
                openDate = nil
            } label: {
                HStack(spacing: 8) {
                    Text(exactOpen ? "\u{2013}" : "+").foregroundStyle(Parchment.accent).frame(width: 10)
                    Text("Exact dates").foregroundStyle(Parchment.inkSoft)
                }
                .font(.mono(11, relativeTo: .caption))
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            .accessibilityValue(exactOpen ? "expanded" : "collapsed")
            .accessibilityIdentifier("filters-range:exact")
            if exactOpen {
                dateRow("From", .from)
                dateRow("To", .to)
            }
        }
    }

    /// One end of the exact range: a row that opens an inline calendar, one at a time. A compact system date picker would
    /// open a second popover over this one.
    @ViewBuilder private func dateRow(_ title: String, _ end: DateEnd) -> some View {
        let iso = end == .from ? filter.from : filter.to
        let date = Self.iso.date(from: iso)
        Button {
            openDate = openDate == end ? nil : end
        } label: {
            HStack {
                Text(title).font(.cochin(15, relativeTo: .body)).foregroundStyle(Parchment.ink)
                Spacer(minLength: 8)
                // An empty end reads as words in soft ink, apart from the accent dash that shuts Exact dates.
                Text(date?.formatted(date: .abbreviated, time: .omitted) ?? "Not set")
                    .font(.mono(13, relativeTo: .callout)).foregroundStyle(date == nil ? Parchment.inkSoft : Parchment.accent)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Rectangle().fill(Parchment.line).frame(height: 1) }
        .accessibilityLabel("\(title) date")
        .accessibilityValue(date?.formatted(date: .abbreviated, time: .omitted) ?? "none")
        .accessibilityIdentifier("filters-\(end.rawValue)")
        if openDate == end {
            DayCalendar(picked: date) { picked in
                var next = filter
                if end == .from { next.from = Self.iso.string(from: picked) } else { next.to = Self.iso.string(from: picked) }
                rows.setRange(next)
            }
        }
    }

    /// The `yyyy-MM-dd` a web date input holds, in the device's own day.
    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}

/// A month grid that marks no day until one is picked, so today can be picked too. SwiftUI's graphical `DatePicker` always
/// marks a day, and reports no tap on it.
private struct DayCalendar: UIViewRepresentable {
    let picked: Date?
    let pick: (Date) -> Void

    private static let gregorian = Calendar(identifier: .gregorian)

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UICalendarView {
        let view = UICalendarView()
        view.calendar = Self.gregorian
        view.tintColor = UIColor(Parchment.accent)
        view.selectionBehavior = UICalendarSelectionSingleDate(delegate: context.coordinator)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if let picked { view.visibleDateComponents = day(picked) }
        return view
    }

    func updateUIView(_ view: UICalendarView, context: Context) {
        context.coordinator.pick = pick
        context.coordinator.picked = picked.map(day)
        guard let selection = view.selectionBehavior as? UICalendarSelectionSingleDate else { return }
        let now = picked.map(day)
        let shown = selection.selectedDate
        if shown?.day != now?.day || shown?.month != now?.month || shown?.year != now?.year {
            selection.setSelected(now, animated: false)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICalendarView, context: Context) -> CGSize? {
        guard let width = proposal.width else { return nil }
        let fitted = uiView.systemLayoutSizeFitting(CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
                                                    withHorizontalFittingPriority: .required,
                                                    verticalFittingPriority: .fittingSizeLevel)
        return CGSize(width: width, height: fitted.height)
    }

    private func day(_ date: Date) -> DateComponents {
        Self.gregorian.dateComponents([.calendar, .year, .month, .day], from: date)
    }

    final class Coordinator: NSObject, UICalendarSelectionSingleDateDelegate {
        var pick: (Date) -> Void = { _ in }
        var picked: DateComponents?

        /// A second tap on the picked day clears the grid's mark and reports nil. The end keeps its date, so the day is
        /// marked again.
        func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate components: DateComponents?) {
            guard let components else { return selection.setSelected(picked, animated: false) }
            picked = components
            if let date = Calendar(identifier: .gregorian).date(from: components) { pick(date) }
        }
    }
}

/// The number of days under "Last…". It holds its own text, so a list read that lands late never rewrites what is being typed.
private struct DaysField: View {
    let saved: String
    var focus: FocusState<Bool>.Binding
    let changed: (String) -> Void
    @State private var text = ""

    var body: some View {
        TextField("21", text: $text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .font(.mono(13, relativeTo: .callout)).foregroundStyle(Parchment.ink)
            .focused(focus)
            .frame(width: 52, height: 44)
            .accessibilityLabel("Number of days")
            .accessibilityIdentifier("filters-days")
            .onAppear { text = saved }
            .onChange(of: saved) { _, now in if now != text { text = now } }
            .onChange(of: text) { _, now in if now != saved { changed(now) } }
    }
}

/// One row of the popover's card, as one container a test can find.
private struct PopoverRow: ViewModifier {
    let id: String

    func body(content: Content) -> some View {
        content.accessibilityElement(children: .contain).accessibilityIdentifier(id)
    }
}
