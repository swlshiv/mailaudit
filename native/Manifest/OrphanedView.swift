import ManifestKit
import Observation
import SwiftUI

/// Orphaned's paint: a part's token name through Parchment (OrphanedPaint holds the choice and has the unit test).
private func paint(_ part: OrphanedPaint.Part) -> Color {
    OrphanedPaint.token(part).map(Parchment.color) ?? .clear
}

/// The Orphaned tab: envelopes parked until the owner says which package they came from.
/// Candidates are offered and never chosen, and a tie looks the same for every tied row
/// (orphaned-mail-never-decides). `onChange` runs after a write, so Packages reads the new check-ins.
struct OrphanedView: View {
    let model: OrphanedModel
    let masthead: MastheadModel
    let sync: SyncClient?
    /// nil only until boot has built the photo store.
    let photos: PhotoKit?
    /// One viewer for the screen: a tile on a card, on the Duo's detail page or in a draft opens the same one.
    /// RootView owns it and draws it over the whole window, tab bar included, as the web's fixed inset-0 viewer is.
    let viewer: PhotoViewerModel
    let openSync: () -> Void
    let onChange: () async -> Void
    @Environment(\.duoSpread) private var spread
    /// The envelope the open Duo's right page shows. nil until a cell is tapped, which shows the first (the mockup selects one at open).
    @State private var picked: String?

    private var pages: (left: CGRect, right: CGRect)? { spread.pages(for: .orphaned) }
    private var current: Envelope? { pickedOrFirst(model.envelopes, picked: picked, id: \.id) }

    var body: some View {
        Group {
            if let pages {
                // The mockup (pose 9) draws one cell per envelope on the left page, and the envelope's heading, candidates and Assign on the right.
                // The masthead and the record control are not drawn there. Default, not owner: they keep the one-page order, at the top of the left page.
                DuoPages(pages: pages) { list.overlay(alignment: .bottom) { errorBar } } right: { detail }
            } else {
                list.overlay(alignment: .bottom) { errorBar }
            }
        }
        .task { try? await model.load() }
        .overlay(alignment: .topLeading) { if DiscardLapses.exposed { DiscardLapsesProbe() } }    }

    private var detail: some View {
        ScrollView {
            // While the composer is open on the left for this envelope, a card here would show a second, stale copy.
            if let env = current, model.composing != .edit(env.id) {
                EnvelopeCard(model: model, env: env, photos: photos, viewer: viewer, onChange: onChange, page: .detail).padding(16)
            }
        }
        .id(current?.id)  // a new pick starts a fresh page: an armed Discard, show-all and scroll do not carry over
    }

    @ViewBuilder private var errorBar: some View {
        if let e = model.error {
            Text(e).font(.cochin(13, relativeTo: .footnote)).foregroundStyle(paint(.entry))
                .padding(12).frame(maxWidth: .infinity)
                .background(paint(.cardSurface))
                .overlay(alignment: .top) { Rectangle().fill(paint(.cardBorder)).frame(height: 1) }
                .accessibilityIdentifier("orphaned-error")
        }
    }

    private var emptyLine: some View {
        Text(OrphanedNotice.emptyLine).font(.cochin(14, relativeTo: .body)).foregroundStyle(paint(.emptyLine))
            .frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.vertical, 28).padding(.horizontal, 8)
            .accessibilityIdentifier("orphaned-empty")
    }

    private var list: some View {
        // A drag on the list hides the composer's keys, so the tab bar under them can be reached. Only this tab asks, so the other tabs keep
        // their keys. Owner ruling: `ux-house-rules-govern`, section "Orphaned composer keys".
        MastheadScreen(masthead: masthead, tab: .orphaned, sync: sync, openSync: openSync, dismissesKeyboard: true) {
            VStack(alignment: .leading, spacing: 12) {
                if model.composing == .new {
                    ComposerView(model: model, target: .new, photos: photos, viewer: viewer, onChange: onChange)
                } else {
                    Button { model.open(.new) } label: {
                        Text("+ Record an Envelope").font(.cochin(15, relativeTo: .body).weight(.bold))
                            .foregroundStyle(paint(.recordText)).frame(maxWidth: .infinity, minHeight: 44)
                            .padding(.vertical, 4)
                            .background(paint(.recordFill), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("orphaned-record")
                }
                ForEach(Array(model.envelopes.enumerated()), id: \.element.id) { i, env in
                    if let u = model.undo, u.index == i { UndoNoticeView(model: model, notice: u, onChange: onChange) }
                    if model.composing == .edit(env.id) {
                        ComposerView(model: model, target: .edit(env.id), photos: photos, viewer: viewer, onChange: onChange)
                    } else {
                        EnvelopeCard(model: model, env: env, photos: photos, viewer: viewer, onChange: onChange,
                                     page: pages == nil ? .full : .cell(selected: env.id == current?.id) { picked = env.id })
                    }
                }
                // The pile emptied out from under the notice: it still needs somewhere to go.
                if let u = model.undo, u.index >= model.envelopes.count { UndoNoticeView(model: model, notice: u, onChange: onChange) }
                if model.envelopes.isEmpty && model.composing != .new {
                    emptyLine
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }
}

/// How many armed Discard asks have lapsed on their own timer (4 s unless a UI test lengthens it) since launch. It lives outside the card's state, so a pick
/// that destroys the card does not reset it. The UI test reads it to tell a carried-over ask from one that simply timed out.
@MainActor @Observable final class DiscardLapses {
    static let shared = DiscardLapses()
    /// Only a seeded UI run exposes the count; a user's VoiceOver never meets it.
    static let exposed = ProcessInfo.processInfo.arguments.contains("-ManifestUITestSeed")
    private(set) var count = 0
    func lapsed() { count += 1 }
}

/// The count as one 1 pt clear element: it takes no layout, takes no touch, and is exposed to XCUITest only.
private struct DiscardLapsesProbe: View {
    var body: some View {
        Color.clear.frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Discard lapses")
            .accessibilityValue("\(DiscardLapses.shared.count)")
            .accessibilityIdentifier("discard-lapses")
    }
}

/// A raised parchment card: card fill, a 1pt border, radius 8 and the web's small shadow.
private struct CardChrome: ViewModifier {
    let border: OrphanedPaint.Part
    func body(content: Content) -> some View {
        content
            // The shadow sits on the fill, not the card: a shadow on the card is drawn under every leaf view in it.
            .background(RoundedRectangle(cornerRadius: 8).fill(paint(.cardSurface)).shadow(color: Parchment.shadow, radius: 2, y: 1))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(border), lineWidth: 1))
    }
}

private struct Rule: View {
    var body: some View { Rectangle().fill(paint(.cardBorder)).frame(height: 1) }
}

/// A mono micro-label: uppercase, tracked, inkSoft.
private func micro(_ s: String, size: CGFloat, tracking: CGFloat) -> some View {
    Text(s.uppercased()).font(.mono(size, relativeTo: .caption)).tracking(tracking * size).foregroundStyle(paint(.microLabel))
}

private struct UndoNoticeView: View {
    let model: OrphanedModel
    let notice: UndoNotice
    let onChange: () async -> Void

    var body: some View {
        UndoNoticeBar(line: OrphanedNotice.undoLine(matchedQty: notice.matchedQty, pkgLabel: notice.pkgLabel, leftoverQty: notice.leftoverQty),
                      undoID: "orphaned-undo",
                      undo: { try? await model.undoAssign(); await onChange() },
                      dismiss: { model.dismissUndo() })
    }
}

/// Where the Save row ends and where the keys start, both in window points. A reference box, so a scroll frame that moves the row
/// redraws nothing.
private final class KeyGauge {
    var rowBottom: CGFloat?
    var keysTop: CGFloat?
}

private struct ComposerView: View {
    let model: OrphanedModel
    let target: ComposerTarget
    let photos: PhotoKit?
    let viewer: PhotoViewerModel
    let onChange: () async -> Void
    @State private var found: [Suggestion] = []
    /// One of `found` is the typed text already, so there is nothing to add as typed.
    @State private var exact = false
    /// The note field's own text. The draft drops a line break, so the field must change its text itself to drop it on screen.
    @State private var noteText = ""
    private enum Field { case name, note }
    @FocusState private var focused: Field?
    @Environment(\.scrollTo) private var scrollTo
    @Environment(\.duoSpread) private var spread
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var gauge = KeyGauge()
    /// Room under the composer while the keys are up, so the page can scroll Save above them. Save is the page's last row, so
    /// without this the scroll stops at the page's end and Save stays under the keys' prediction strip (debt `orphaned-composer-contrast`).
    @State private var keysRoom: CGFloat = 0

    /// The Save row's bottom stays this far above the keys' reported top. A choice (the mockup `orphaned-composer-contrast`), not a
    /// measurement. On the iPhone 18 Pro the reported top is the prediction strip's top, so this is 12 pt clear of the strip. The
    /// 44 pt strip that `duo-fold-and-keyboard` records above the open Duo's reported frame is not added to the margin. The Duo's
    /// reported frame against this is unmeasured (`duo-keyboard-gap-unmeasured`).
    private static let keyMargin: CGFloat = 12
    /// A shortfall under this starts no scroll, so a sub-point miss of the row's bottom margin does not move the page. A bandaid: 2 pt is a
    /// chosen threshold, not a measured one.
    private static let deadband: CGFloat = 2
    private static let saveRow = "orphaned-composer-save-row"
    /// The open Duo's left page, where the composer sits in a page the keys do not reach the way they reach the iPhone's.
    private var onSpread: Bool { spread.pages(for: .orphaned) != nil }
    private var draft: EnvelopeDraft { model.draft(for: target) }

    var body: some View {
        let d = draft
        let typed = d.input.trimmingCharacters(in: .whitespacesAndNewlines)
        let asTyped = !typed.isEmpty && !exact
        let cards = d.entries.reduce(0) { $0 + $1.qty }
        VStack(alignment: .leading, spacing: 8) {
            micro(target == .new ? "New envelope" : "Edit envelope", size: 11, tracking: 0.14)
                .accessibilityAddTraits(.isHeader)
            // A vertical-axis field is a text view, which the audit does not call clipped at large type (a one-line UITextField is).
            // Its Return key types a newline, so a newline is read as the submit.
            // Its hit region is its line height: at two lines it clears 44pt in Cochin (one Cochin line is 18pt).
            TextField("Card name", text: Binding(get: { model.draft(for: target).input }, set: { v in
                if let nl = v.firstIndex(of: "\n") {
                    let typed = String(v[..<nl])
                    model.setInput(typed, for: target)
                    Task { try? await model.addName(typed, for: target) }
                } else { model.setInput(v, for: target) }
            }), prompt: Text("Type a card name\u{2026}").foregroundStyle(paint(.note)), axis: .vertical)
                .lineLimit(2...3).inputBox().focused($focused, equals: .name).submitLabel(.done)
                .autocorrectionDisabled().textInputAutocapitalization(.words)
                .onSubmit { Task { try? await model.addName(model.draft(for: target).input, for: target) } }
                .accessibilityLabel("Card name")
                .accessibilityIdentifier("orphaned-input")
            if !found.isEmpty || asTyped {
                VStack(spacing: 0) {
                    ForEach(Array(found.enumerated()), id: \.element.name) { i, s in
                        if i > 0 { Rule() }
                        Button { Task { try? await model.addName(s.name, for: target) } } label: {
                            HStack {
                                Text(s.name).font(.cochin(14, relativeTo: .body)).foregroundStyle(paint(.entry))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text("\(s.qty) out \u{00B7} \(s.sellerCount) seller\(s.sellerCount == 1 ? "" : "s")")
                                    .font(.mono(10.5, relativeTo: .caption)).foregroundStyle(paint(.note))
                            }
                            .padding(.vertical, 8).padding(.horizontal, 12).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("suggestion:\(s.name)")
                    }
                    if asTyped {
                        if !found.isEmpty { Rule() }
                        Button { Task { try? await model.addName(typed, for: target) } } label: {
                            Text("Add \u{201C}\(typed)\u{201D} as Typed").font(.cochin(13, relativeTo: .footnote))
                                .foregroundStyle(paint(.advisoryText))
                                .padding(.vertical, 8).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .background(paint(.advisoryFill))
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("orphaned-add-typed")
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(.candidateBorder), lineWidth: 1))
            }
            if !d.entries.isEmpty {
                VStack(spacing: 0) {
                    Rule()
                    ForEach(Array(d.entries.enumerated()), id: \.offset) { i, e in
                        HStack(spacing: 0) {
                            Text(e.name).font(.cochin(14, relativeTo: .body)).foregroundStyle(paint(.entry))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            stepper("\u{2013}", e.qty > 1 ? "One fewer \(e.name)" : "Remove \(e.name)") { model.setQty(e.qty - 1, at: i, for: target) }
                            Text("\(e.qty)").font(.mono(13, relativeTo: .caption)).foregroundStyle(paint(.entry)).frame(minWidth: 20)
                            stepper("+", "One more \(e.name)") { model.setQty(e.qty + 1, at: i, for: target) }
                        }
                        .padding(.leading, 12)
                        Rule()
                    }
                }
                .padding(.top, 8)
            }
            TextField("Note", text: $noteText,
                      prompt: Text("Note (optional) \u{2014} tracking #, sender, mailer\u{2026}").foregroundStyle(paint(.note)), axis: .vertical)
                .lineLimit(2...3).inputBox().focused($focused, equals: .note).accessibilityIdentifier("orphaned-note")
                .onChange(of: noteText) { _, text in
                    let line = String(text.filter { !$0.isNewline })
                    if line != text { noteText = line }
                    // Only a real change makes a draft, so opening an edit holds nothing.
                    if line != model.draft(for: target).note { model.setNote(line, for: target) }
                }
                .onChange(of: d.note, initial: true) { _, note in if note != noteText { noteText = note } }
            if let photos {
                // The button row and its strip sit in a zero-gap stack: the strip's own 20pt top room (the Remove marks' reach)
                // is the whole 20pt from the button row to the tile tops, as the mockup draws it.
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        PhotoAddButton(kit: photos) { model.addPhoto($0, for: target) }
                        Spacer(minLength: 0)
                    }
                    if !d.photos.isEmpty {
                        PhotoStrip(ids: d.photos, store: photos.store, viewer: viewer, epoch: photos.epoch,
                                   onRemove: { model.removePhoto($0, for: target) })
                    }
                }
            }
            // At an accessibility size the footer stacks, so no label breaks mid-word.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Text("\(cards) card\(cards == 1 ? "" : "s")").font(.mono(11, relativeTo: .caption)).foregroundStyle(paint(.note))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { model.cancel() } label: { MiniLabel(title: "Cancel") }
                    .buttonStyle(.plain).accessibilityIdentifier("orphaned-cancel")
                // Empty Save is disabled, so VoiceOver reports it Disabled.
                let ready = !d.entries.isEmpty
                let title = OrphanedModel.saveTitle(target)
                Button { Task { try? await model.save(target); await onChange() } } label: {
                    ready
                        ? MiniLabel(title: title, bold: true, text: paint(.saveReadyText), fill: paint(.saveReadyFill), border: paint(.saveReadyFill))
                        : MiniLabel(title: title, text: paint(.saveEmptyText), border: paint(.saveEmptyBorder))
                }
                .buttonStyle(.plain).disabled(!ready).accessibilityIdentifier("orphaned-save")
                .accessibilityHint(OrphanedModel.saveReason(cards: cards))
            }
            .padding(.top, 4)
            .padding(.bottom, Self.keyMargin)
            .id(Self.saveRow)
            .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).maxY }) { gauge.rowBottom = $0 }
        }
        .padding(12)
        .modifier(CardChrome(border: .composerBorder))
        .padding(.bottom, keysRoom)
        // The masthead puts the composer low on the page, so the keyboard would cover the lower fields and Save. A scroll
        // view does not follow focus, so the composer keeps Save clear itself: on a focus change, when the keys change frame or
        // finish opening, and when its own height changes (an entry added or removed, the suggestions opening or closing, a field
        // growing). Never on a scroll, so a drag is not fought.
        // On the open Duo's spread it keeps the older move instead: Save to the page's bottom edge on a focus change and once the keys
        // are open, and nothing else. The cause of the earlier margin scroll's failures on the spread is not established.
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { _ in if !onSpread { keepSaveClear() } }
        .onChange(of: focused) { _, f in if f != nil { bringSaveUp() } }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            gauge.keysTop = Self.keysTop(note)
            keysRoom = onSpread ? 0 : Self.keysHeight(note)
            if !onSpread { keepSaveClear() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
            if onSpread { if focused != nil { scrollTo(Self.saveRow) } } else { keepSaveClear() }
        }
        .task(id: d.input) {
            let got = await model.search(for: d.input)
            if !Task.isCancelled { (found, exact) = (got.found, got.exact) }
        }
        .onAppear { focused = .name }
    }

    private func bringSaveUp() {
        if onSpread { scrollTo(Self.saveRow) } else { keepSaveClear() }
    }

    /// Scrolls the Save row (which carries `keyMargin` as its bottom padding) to the bottom of the space above the keys when its bottom lies below the keys' reported top, and does nothing when it is clear,
    /// so the composer moves only when it must (no-layout-shift-under-pointer, the owner's exception for this move). It waits one turn,
    /// so the row's new place has been read when it measures.
    private func keepSaveClear() {
        Task { @MainActor in
            await Task.yield()
            guard focused != nil, let keys = gauge.keysTop, let row = gauge.rowBottom else { return }
            let over = row - keys  // the row's own bottom padding is the margin
            if over > Self.deadband { scrollTo(Self.saveRow) }
        }
    }

    /// How far the keys rise from the window's bottom edge, 0 when they are down.
    private static func keysHeight(_ note: Notification) -> CGFloat {
        guard let top = keysTop(note), let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .flatMap(\.windows).first(where: \.isKeyWindow) else { return 0 }
        return max(0, window.bounds.maxY - top)
    }

    /// The keys' reported top in window points, nil when they are down. The frame arrives in screen points.
    private static func keysTop(_ note: Notification) -> CGFloat? {
        guard let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue,
              let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .flatMap(\.windows).first(where: \.isKeyWindow)
        else { return nil }
        let top = window.convert(end, from: window.screen.coordinateSpace).minY
        return top < window.bounds.maxY ? top : nil
    }

    /// A bare glyph in a 44pt hit frame, as the web stepper draws it.
    private func stepper(_ glyph: String, _ label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(glyph).font(.mono(15, relativeTo: .body)).foregroundStyle(paint(.entry)).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

private struct EnvelopeCard: View {
    /// Where the card is drawn. `.full` is the one-page card. On the open Duo the left page draws `.cell`, the heading and the
    /// entries, and a tap picks the envelope. The right page draws `.detail`, which is the full card.
    enum Page {
        case full
        case cell(selected: Bool, pick: () -> Void)
        case detail
    }

    let model: OrphanedModel
    let env: Envelope
    let photos: PhotoKit?
    let viewer: PhotoViewerModel
    let onChange: () async -> Void
    var page = Page.full
    @State private var showAll = false
    @State private var armed = false
    @Environment(\.askLapse) private var askLapse
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isCell: Bool { if case .cell = page { true } else { false } }
    private var isDetail: Bool { if case .detail = page { true } else { false } }

    var body: some View {
        if case let .cell(selected, pick) = page {
            Button(action: pick) { card }
                .buttonStyle(.plain)
                .pickedMark(selected)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("orphaned-cell:\(env.id)")
        } else {
            card
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("envelope:\(env.id)")
        }
    }

    private var card: some View {
        let ranked = model.ranked(for: env.id)
        let total = env.entries.reduce(0) { $0 + $1.qty }
        let shown = showAll ? ranked.list : Array(ranked.list.prefix(3))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                micro("Envelope \u{00B7} \(Date(timeIntervalSince1970: env.createdAt / 1000).formatted(.iso8601.year().month().day())) \u{00B7} \(total) card\(total == 1 ? "" : "s")", size: 11, tracking: 0.12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .identified(isDetail ? "orphaned-detail-title" : nil)
                if !isCell {
                    let edit = MiniLabel(title: "Edit", size: 11, vertical: 4, horizontal: 8)
                    Button { model.open(.edit(env.id)) } label: { edit }.buttonStyle(.plain).accessibilityIdentifier("orphaned-edit:\(env.id)")
                        .outsetHit(sizedBy: edit.pill)
                    // Armed, the button itself fills red with card text, as the web's does (src/app.jsx EnvelopeCard).
                    let discard = MiniLabel(title: "Discard", size: 11, text: paint(armed ? .armedText : .discardText),
                                            fill: paint(armed ? .armedFill : .cardSurface), border: paint(armed ? .armedFill : .discardBorder),
                                            vertical: 4, horizontal: 8)
                    Button(role: .destructive) { armed.toggle() } label: { discard }
                        .buttonStyle(.plain).accessibilityIdentifier("discard:\(env.id)")
                        .outsetHit(sizedBy: discard.pill)
                }
            }
            .padding(.top, 12).padding(.horizontal, 12).padding(.bottom, 8)
            // A solid backdrop under the header's buttons: the audit reads their contrast against it.
            .background(paint(.cardSurface), in: UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8))
            .overlay(alignment: .bottomTrailing) {
                // The ask hangs below the row, so arming moves nothing (no-layout-shift-under-pointer).
                if armed {
                    let panel = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
                    panel {
                        Button { armed = false } label: { MiniLabel(title: "Cancel", size: 11, vertical: 4, horizontal: 8) }.buttonStyle(.plain).takesFirstFocus(armed: true)
                        Button(role: .destructive) {
                            armed = false
                            Task { try? await model.discard(envelope: env.id); await onChange() }
                        } label: {
                            MiniLabel(title: "Tap Again to Discard \(total) Card\(total == 1 ? "" : "s")", size: 11, bold: true,
                                      text: paint(.armedText), fill: paint(.armedFill), border: paint(.armedFill),
                                      vertical: 4, horizontal: 8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(4).modifier(CardChrome(border: .discardBorder))
                    // Its top sits 4pt under the header, whatever height the header has at the current type size.
                    .padding(.trailing, 12).alignmentGuide(.bottom) { $0[.top] - 4 }.zIndex(1)
                }
            }
            .zIndex(1)
            // The web's 8 above the strip is the outer stack's gap; the entries and note keep their own 4.
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(env.entries.enumerated()), id: \.offset) { _, e in
                        HStack {
                            Text(e.qty > 1 ? "\u{00D7}\(e.qty) \(e.name)" : e.name).font(.cochin(13.5, relativeTo: .body))
                                .foregroundStyle(paint(.entry)).frame(maxWidth: .infinity, alignment: .leading)
                            if model.hasNoOutstandingCopy(e, in: env.id) {
                                Text("no outstanding copy").font(.mono(10, relativeTo: .caption)).foregroundStyle(paint(.advisoryText))
                                    .padding(.horizontal, 8).background(paint(.advisoryFill), in: Capsule())
                            }
                        }
                    }
                    if !env.note.isEmpty {
                        Text(env.note).font(.mono(11, relativeTo: .caption)).foregroundStyle(paint(.note)).padding(.top, 4)
                    }
                }
                if !isCell, let photos, !env.photos.isEmpty {
                    PhotoStrip(ids: env.photos, store: photos.store, viewer: viewer, epoch: photos.epoch,
                               createdAt: env.createdAt, lost: photos.run.lost)
                }
            }
            .padding(.horizontal, 12).padding(.bottom, isCell ? 12 : 8)
            if !isCell {
            Rule()
            VStack(alignment: .leading, spacing: 8) {
                if ranked.list.isEmpty {
                    Text("No outstanding package accounts for any of these. It\u{2019}ll start matching if a later import brings in the order.")
                        .font(.cochin(13, relativeTo: .footnote)).foregroundStyle(paint(.note))
                } else {
                    micro("Could have come from", size: 10.5, tracking: 0.12)
                    if let tie = OrphanedNotice.tieLine(tied: ranked.tied) {
                        AdvisoryText(line: tie, font: .cochin(12.5, relativeTo: .footnote)).accessibilityIdentifier("orphaned-tie")
                    }
                    ForEach(shown, id: \.pkg.gk) { c in CandidateRow(model: model, env: env, ranked: ranked, c: c, onChange: onChange) }
                    if ranked.list.count > 3 {
                        Button { showAll.toggle() } label: {
                            Text(showAll ? "Show Fewer" : "Show \(ranked.list.count - 3) More Candidate\(ranked.list.count == 4 ? "" : "s")")
                                .font(.mono(11, relativeTo: .caption)).underline().foregroundStyle(paint(.note))
                                .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 8).padding(.horizontal, 12).padding(.bottom, 12)
            }
        }
        .task(id: armed) {
            guard armed else { return }
            // A cancelled sleep (a pick that destroys the card, Cancel, a re-tap or Confirm) is not a lapse.
            do { try await Task.sleep(for: askLapse) } catch { return }
            guard !Task.isCancelled else { return }
            // The count goes up in the step that clears the ask, so a reader that sees the ask gone also sees the count.
            DiscardLapses.shared.lapsed()
            armed = false
        }
        .modifier(CardChrome(border: .cardBorder))
    }
}

private struct CandidateRow: View {
    let model: OrphanedModel
    let env: Envelope
    let ranked: Ranked
    let c: Candidate
    let onChange: () async -> Void

    var body: some View {
        let sure = ranked.emphasized(c)
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(c.pkg.seller).font(.cochin(14, relativeTo: .body).weight(.bold)).foregroundStyle(paint(.seller))
                    .lineLimit(1).truncationMode(.tail).minimumScaleFactor(0.5)
                Text([c.pkg.date, model.isUntracked(c.pkg.gk) ? "\u{25CB} untracked" : "", c.pkg.orderId].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
                    .font(.mono(10.5, relativeTo: .caption)).foregroundStyle(paint(.candidateMeta))
                Text(fit).font(sure ? .mono(11, relativeTo: .caption).weight(.bold) : .mono(11, relativeTo: .caption))
                    .foregroundStyle(paint(sure ? .fitExact : .fitPlain))
                    .accessibilityIdentifier(sure ? "exact:\(c.pkg.gk)" : "fit:\(c.pkg.gk)")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // One tap assigns. The row is the same size whether the candidate is tied or not.
            Button { Task { try? await model.assign(envelope: env.id, to: c.pkg.gk); await onChange() } } label: {
                MiniLabel(title: "This One", horizontal: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("This One, \(c.pkg.seller)").accessibilityIdentifier("assign:\(c.pkg.gk)")
        }
        .padding(8)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(.candidateBorder), lineWidth: 1))
    }

    private var fit: String {
        c.exact ? "explains all \(c.matchedQty) \u{00B7} nothing left over"
            : "\(c.matchedQty) of \(c.entriesTotal) cards" + (c.pkgLeft > 0 ? " \u{00B7} \(c.pkgLeft) more still owed" : " \u{00B7} whole package")
    }
}

private extension View {
    /// The view with an accessibility identifier, or as it is when `id` is nil.
    @ViewBuilder func identified(_ id: String?) -> some View {
        if let id { accessibilityIdentifier(id) } else { self }
    }

    /// The plain style, so the field's height follows its text at large Dynamic Type; the rounded-border style is a fixed-height UITextField and the audit calls its text clipped.
    /// Cochin 16: 16pt or more stops iOS zoom on focus. The caller sets lineLimit(2...3), so the hit region clears 44pt.
    func inputBox() -> some View {
        textFieldStyle(.plain).font(.cochin(16, relativeTo: .body)).foregroundStyle(paint(.entry))
            .padding(.horizontal, 12).frame(minHeight: 48)
            .background(paint(.cardSurface), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(paint(.candidateBorder), lineWidth: 1))
    }
}
