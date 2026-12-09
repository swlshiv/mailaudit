import ManifestKit
import SwiftUI
import UIKit

/// The Canceled page, a page of the Ledger tab (src/app.jsx, the `onCanceled` section; canceled-orders-leave-the-list): the
/// orders their import marks canceled, each a dashed card. Reference only, for cross-checking refunds: it holds no control
/// and no count reads it. The system bar carries "‹ Ledger", and the title with its count. On the open Duo the cards stand in
/// two columns, one per page, so none crosses the fold, and the title heads the left page: the bar would centre it on the fold.
struct CanceledPage: View {
    let options: ViewOptions
    @Environment(\.duoSpread) private var spread

    private var pages: (left: CGRect, right: CGRect)? {
        if case let .sideBySide(left, right) = spread { (left, right) } else { nil }
    }

    private var orders: [CanceledPackage] { options.canceled }

    var body: some View {
        ScrollView {
            if let pages { columns(pages) } else { column.padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 16) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Canceled orders")
        .accessibilityIdentifier("canceled-page")
        .background { BackButtonIdentifier(id: "canceled-back") }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if pages == nil { ToolbarItem(placement: .principal) { title(size: 20, style: .title3) } }
        }
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Parchment.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 8) {
            if orders.isEmpty { empty } else { caption; ForEach(orders, id: \.gk, content: card) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func columns(_ pages: (left: CGRect, right: CGRect)) -> some View {
        let half = (orders.count + 1) / 2
        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                title(size: 34, style: .largeTitle)
                if orders.isEmpty { empty } else { caption; ForEach(orders.prefix(half), id: \.gk, content: card) }
            }
            .padding(.horizontal, 16)
            .frame(width: pages.left.width, alignment: .leading)
            Color.clear.frame(width: pages.right.minX - pages.left.maxX, height: 0)
            VStack(alignment: .leading, spacing: 8) {
                // The room of the title above the other column, so the first card of each stands level.
                title(size: 34, style: .largeTitle).hidden()
                if !orders.isEmpty {
                    caption.hidden()
                    ForEach(orders.dropFirst(half), id: \.gk, content: card)
                }
            }
            .padding(.horizontal, 16)
            .frame(width: pages.right.width, alignment: .leading)
        }
        .padding(.top, 8).padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func title(size: CGFloat, style: Font.TextStyle) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Canceled").font(.cochin(size, relativeTo: style)).foregroundStyle(Parchment.ink)
            Text("\(options.canceledCount)").font(.mono(13, relativeTo: .footnote)).foregroundStyle(Parchment.inkSoft)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var empty: some View {
        Text("No canceled orders. An order shows here when its import marks it canceled.")
            .font(.cochin(17, relativeTo: .body)).foregroundStyle(Parchment.inkSoft).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.top, 24).padding(.horizontal, 24)
    }

    private var caption: some View {
        let (lines, count) = (options.canceledCount, orders.count)
        return Text("\(lines) line\(lines == 1 ? "" : "s") in \(count) order\(count == 1 ? "" : "s"), for cross-checking refunds")
            .textCase(.uppercase).font(.mono(11, relativeTo: .caption)).tracking(1.54).foregroundStyle(Parchment.inkSoft)
            .padding(.bottom, 4)
    }

    private func card(_ order: CanceledPackage) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(order.seller).font(.cochin(14, relativeTo: .body).weight(.bold)).lineLimit(1)
                    Text((order.date.isEmpty ? "" : "\(order.date) \u{00B7} ") + order.orderId)
                        .font(.mono(11, relativeTo: .caption)).lineLimit(1)
                }
                .foregroundStyle(Parchment.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("CANCELED").font(.mono(11, relativeTo: .caption).weight(.bold)).tracking(1.1).foregroundStyle(Parchment.red)
                    .padding(.horizontal, 8)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Parchment.red, lineWidth: 1.5))
                    .fixedSize()
            }
            .padding(.bottom, 4)
            ForEach(order.items, id: \.key) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text((item.qty > 1 ? "\u{00D7}\(item.qty) " : "") + item.name).font(.cochin(12.5, relativeTo: .footnote))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("$" + String(format: "%.2f", item.price * Double(item.qty)))  // the web's toFixed(2)
                        .font(.mono(11.5, relativeTo: .caption)).fixedSize()
                }
                .foregroundStyle(Parchment.inkSoft).padding(.vertical, 4)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.inkSoft, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("canceled-order:\(order.gk)")
    }
}

/// Gives the system back button an id a UI test can find. iOS names that button "BackButton" and ignores the id on a back
/// item of ours, and a button of our own in its place would lose the edge swipe back (design note 9). A bandaid: it looks the
/// button up in the bar by iOS's own name, so a release that renames it only loses the id.
private struct BackButtonIdentifier: UIViewControllerRepresentable {
    let id: String

    func makeUIViewController(context: Context) -> Probe { Probe(id: id) }
    func updateUIViewController(_ probe: Probe, context: Context) {}

    final class Probe: UIViewController {
        private let id: String

        init(id: String) {
            self.id = id
            super.init(nibName: nil, bundle: nil)
            view.isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if let bar = navigationController?.navigationBar { name(in: bar) }
        }

        private func name(in view: UIView) {
            if view.accessibilityIdentifier == "BackButton" { view.accessibilityIdentifier = id }
            view.subviews.forEach(name(in:))
        }
    }
}
