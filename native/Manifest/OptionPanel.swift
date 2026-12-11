import SwiftUI

/// One choice of an option grid.
struct OptionCell {
    let id: String
    let label: String
    let on: Bool
    let action: () -> Void
}

/// The web's option grid under a popover row (`optGrid`, `optCell`, `panelWrap` in src/app.jsx): cells 44 tall in a grid
/// whose 1pt gaps show the line colour, the picked one filled with the accent. The last cell of an unfinished row spans what
/// is left of it, as the web's By month and its last sort do. `extra` holds a sub row of its own, such as the Last stepper.
struct OptionPanel<Extra: View>: View {
    let columns: Int
    let cells: [OptionCell]
    @ViewBuilder var extra: Extra

    @Environment(\.dynamicTypeSize) private var typeSize

    /// One column at an accessibility size, so a label that `lineLimit(1)` would cut shows whole. It follows the type size
    /// alone, never a tap, so no cell moves under the pointer.
    private var cols: Int { typeSize.isAccessibilitySize ? 1 : columns }

    private var rows: [[OptionCell]] {
        stride(from: 0, to: cells.count, by: cols).map { Array(cells[$0..<min($0 + cols, cells.count)]) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Grid(horizontalSpacing: 1, verticalSpacing: 1) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.element.id) { i, cell in
                            button(cell).gridCellColumns(i == row.count - 1 ? cols - row.count + 1 : 1)
                        }
                    }
                }
            }
            .padding(1)
            .background(Parchment.line)
            .padding(.top, 8)
            extra
        }
        .padding(.horizontal, 8).padding(.top, 4).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(Parchment.line).frame(height: 1) }
    }

    private func button(_ cell: OptionCell) -> some View {
        Button(action: cell.action) {
            Text(cell.label).font(.mono(11.5, relativeTo: .caption)).lineLimit(1)
                .foregroundStyle(cell.on ? Parchment.card : Parchment.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(cell.on ? Parchment.accent : Parchment.card)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(cell.on ? .isSelected : [])
        .accessibilityIdentifier(cell.id)
    }
}

extension OptionPanel where Extra == EmptyView {
    init(columns: Int, cells: [OptionCell]) {
        self.init(columns: columns, cells: cells) { EmptyView() }
    }
}
