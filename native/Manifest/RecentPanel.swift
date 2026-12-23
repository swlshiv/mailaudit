import ManifestKit
import SwiftUI

/// The Recent panel of the Ledger tab (src/app.jsx `RecentPanel`, mockup docs/design/recent-log-native): day headings
/// that stick to the top of a list of at most 360 pt, and rows of one height. The 72 pt right cell is a row's only
/// control, and only on a live row; an end state is plain text in the same cell, so a row keeps its size.
struct RecentPanel: View {
    let days: [RecentDay]
    /// Set when an Undo could not be saved. It sits under the list, so no row moves.
    let failure: String?
    let undo: (String) -> Void

    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 72
    @ScaledMetric(relativeTo: .caption) private var headingHeight: CGFloat = 28
    private static let listMost: CGFloat = 360

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if days.isEmpty {
                Text("Nothing logged yet.").font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft)
            } else {
                list
            }
            if let failure {
                Text(failure).font(.cochin(13.5, relativeTo: .footnote)).foregroundStyle(Parchment.accent)
            }
        }
        .padding(.top, 4).padding(.horizontal, 8).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Parchment.paper)
        .overlay(alignment: .top) { Rectangle().fill(Parchment.line).frame(height: 1) }
    }

    private var list: some View {
        let rows = days.reduce(0) { $0 + $1.rows.count }
        return ScrollView {
            LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                ForEach(days, id: \.label) { day in
                    Section {
                        ForEach(Array(day.rows.enumerated()), id: \.element.id) { i, row in
                            RecentRowView(row: row, ruled: i > 0, height: rowHeight) { undo(row.id) }
                        }
                    } header: { heading(day.label) }
                }
            }
        }
        .frame(height: min(Self.listMost, CGFloat(rows) * rowHeight + CGFloat(days.count) * headingHeight))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recent actions")
        .accessibilityIdentifier("recent-list")
    }

    private func heading(_ label: String) -> some View {
        Text(label).font(.mono(11, relativeTo: .caption)).tracking(1.8).foregroundStyle(Parchment.inkSoft)
            .lineLimit(1).padding(.bottom, 6)
            .frame(maxWidth: .infinity, minHeight: headingHeight, maxHeight: headingHeight, alignment: .bottomLeading)
            .background(Parchment.paper)
            .overlay(alignment: .bottom) { Rectangle().fill(Parchment.line).frame(height: 1) }
            .accessibilityAddTraits(.isHeader)
    }
}

private struct RecentRowView: View {
    let row: RecentRow
    let ruled: Bool
    let height: CGFloat
    let undo: () -> Void

    @Environment(\.duoSpread) private var spread
    @State private var leading: CGFloat = 0

    /// On the open Duo the words end 12 pt before the fold; the time, the figure and Undo sit on the right page.
    private var wordsMost: CGFloat {
        guard case let .sideBySide(left, _) = spread else { return .infinity }
        return max(0, left.maxX - 12 - leading)
    }

    private func clock(_ ms: Double) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms / 1000))
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    private func micro(_ text: String, _ color: Color) -> some View {
        Text(text.uppercased()).font(.mono(11, relativeTo: .caption)).tracking(1.8).foregroundStyle(color).lineLimit(1)
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    micro(row.label, Parchment.inkSoft).frame(maxWidth: wordsMost, alignment: .leading)
                    Spacer(minLength: 0)
                    Text(clock(row.at)).font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.ink).lineLimit(1).fixedSize()
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(row.subject).font(.cochin(16, relativeTo: .body)).foregroundStyle(Parchment.ink).lineLimit(1)
                        .strikethrough(row.state == "undone", color: Parchment.inkSoft)
                        .frame(maxWidth: wordsMost, alignment: .leading)
                    Spacer(minLength: 0)
                    if !row.figure.isEmpty {
                        Text(row.figure).font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft).lineLimit(1).fixedSize()
                    }
                }
                Group {
                    if row.state == "undone" && row.photoLost {
                        micro("Photo not restored", Parchment.color("manilaInk"))
                    } else {
                        Text(row.seller).font(.cochin(13.5, relativeTo: .footnote)).foregroundStyle(Parchment.inkSoft).lineLimit(1)
                    }
                }
                .frame(maxWidth: wordsMost, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).minX }) { leading = $0 }
            .accessibilityElement(children: .combine)
            cell
        }
        .frame(height: height)
        .overlay(alignment: .top) { if ruled { Rectangle().fill(Parchment.line).frame(height: 1) } }
    }

    @ViewBuilder private var cell: some View {
        if row.state == "live" {
            Button(action: undo) {
                Text("UNDO").font(.mono(11, relativeTo: .caption)).tracking(1.8).foregroundStyle(Parchment.accent)
                    .overlay(alignment: .bottom) { Rectangle().fill(Parchment.line).frame(height: 1).offset(y: 2) }
                    .frame(width: 72, height: height, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(row.undoName)
            .accessibilityIdentifier("recent-undo")
        } else {
            let words: [String] = switch row.state {
            case "undone": ["UNDONE", row.undoneAt.map { clock($0) } ?? ""]
            case "changed": ["CHANGED", "SINCE"]
            default: ["NOTHING", "TO UNDO"]
            }
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(words, id: \.self) { micro($0, Parchment.inkSoft) }
            }
            .frame(width: 72, alignment: .trailing)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("recent-end")
        }
    }
}
