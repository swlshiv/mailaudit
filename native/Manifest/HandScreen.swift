import ManifestKit
import SwiftUI

// Card in Hand on the open iPhone Duo (duo-card-in-hand, new-envelope-ends-an-envelope; mockup poses 1, 2 and 4 of
// docs/design/duo-card-in-hand on origin/archive/design/duo-round2). The query and the held cards sit on the left page,
// the envelope the card came from on the right. Held tall, the answer page is above the fold and the query page below it
// (item 28 a); the mockup's read-only large top page of pose 7 is not built. Typing and holding save nothing: a card checks in by the line's own
// tap, or by Post for held cards (orphaned-mail-never-decides).
//
// The mockup makes Card in Hand the Packages tab itself. Here Packages keeps its one-page layout and a `hand-open`
// control opens this screen over both pages (owner item 35 a); `hand-close` goes back.

/// The two models Card in Hand reads. Built once at boot beside the other tab models.
struct HandKit {
    let hand: HandModel
    let transit: PastTransitModel
}

/// The Packages tab. On two pages, side by side or stacked, it offers Card in Hand and, while that is open, draws it over the tab.
struct PackagesTab: View {
    let model: PackagesModel
    let masthead: MastheadModel
    let sync: SyncClient?
    let openSync: () -> Void
    let notice: String?
    let kit: HandKit?
    /// Handed to PackagesView: runs after a stamp write (a-refund-leaves-every-count).
    let onChange: () async throws -> Void

    @Environment(\.duoSpread) private var spread
    @State private var handOpen = false

    private var twoPages: Bool { spread.pageRects(for: .cardInHand) != nil }

    var body: some View {
        let open = handOpen && twoPages
        let opener: (() -> Void)? = kit != nil && twoPages ? { handOpen = true } : nil
        PackagesView(model: model, masthead: masthead, sync: sync, openSync: openSync, notice: notice, onChange: onChange, openHand: opener, handOpen: open)
            .accessibilityHidden(open)
            .overlay {
                if open, let kit { HandScreen(kit: kit, packages: model, masthead: masthead, onChange: onChange, close: { handOpen = false }) }
            }
    }
}

struct HandScreen: View {
    let kit: HandKit
    let packages: PackagesModel
    let masthead: MastheadModel
    /// PackagesTab's onChange: runs after a write, so Tally and Orphaned read the ledger again (a-refund-leaves-every-count).
    let onChange: () async throws -> Void
    let close: () -> Void

    @Environment(\.duoSpread) private var spread
    @Environment(\.scenePhase) private var scenePhase
    @State private var query = ""
    @FocusState private var fieldFocused: Bool
    /// The names the list showed at the first tap on a match, and the one tapped. While they are set, the list keeps every
    /// row in its place and marks the chosen one; the next keystroke clears both (no-layout-shift-under-pointer).
    @State private var heldNames: [String]?
    @State private var chosen: String?
    /// The chosen name a tap on another match took the place of, until the next read passes it on (HandModel.type).
    @State private var replacing: String?
    /// The envelope the answer page shows. A post leaves it, so the lines you checked in stay under your finger until the next card.
    @State private var shown: String?
    @State private var pastTransit = false
    @State private var pastRead = PastRead.loading
    /// Today's pile and Not normal today (item 79 a): empty until a card is checked in today.
    @State private var dayPile: [HandDayRow] = []
    @State private var dayNotNormal: HandNotNormal?
    /// Set when the day's read throws, so a failed read does not pass for "no check-in today" (ux-unknown-is-not-empty).
    @State private var dayFailure: String?
    /// What a Post left in the offer's slot, so the lines keep their place under the finger that pressed it. It goes with the
    /// next typed card or New envelope.
    @State private var receipt: Receipt?
    /// The system keys are up. The Post bar then sits on the keys, not above the floating tab bar.
    @State private var keysUp = false
    @Environment(\.duoCustomBar) private var customBar
    @Environment(\.dynamicTypeSize) private var typeSize

    private var hand: HandModel { kit.hand }

    var body: some View {
        if let pages = spread.pageRects(for: .cardInHand) {
            DuoPages(pages: pages) { leftPage } right: { rightPage }
                .background(Parchment.paper.ignoresSafeArea())
                .contentShape(Rectangle())
                .task { await loadPast() }
                // The day's end reads the ledger again after each check-in or un-check, and when the late list changes or is read.
                .task(id: DayKey(received: packages.received, past: kit.transit.rows.count, read: pastRead)) { await loadDay() }
                // A screen left open past midnight must not keep yesterday's pile: read again when the app comes back and at the day change.
                .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await loadDay() } } }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in Task { await loadDay() } }
        }
    }

    private struct DayKey: Hashable { let received: [String: Int]; let past: Int; let read: PastRead }

    /// Whether the past-14-days list has been read. Until it has, and after a read that threw, its count is unknown, so
    /// the page never says "All is well." (ux-unknown-is-not-empty).
    private enum PastRead { case loading, read, failed }

    private func loadPast() async {
        do { try await kit.transit.load(); pastRead = .read } catch { pastRead = .failed }
    }

    private func loadDay() async {
        let (now, calendar) = (Date(), Calendar.current)
        do {
            let pile = try await hand.todaysPile(now: now, calendar: calendar)
            let odd = try await hand.notNormalToday(now: now, calendar: calendar, pastCount: pastRead == .read ? kit.transit.rows.count : nil)
            guard !Task.isCancelled else { return }
            (dayPile, dayNotNormal, dayFailure) = (pile, odd, nil)
        } catch {
            guard !Task.isCancelled else { return }
            (dayPile, dayNotNormal, dayFailure) = ([], nil, "Could not read today\u{2019}s check-ins. \(error.localizedDescription)")
        }
    }

    // MARK: left page

    private var leftPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("CH Post").font(.cochin(17, relativeTo: .headline).weight(.bold)).foregroundStyle(Parchment.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text("\(counts.inCount) in \u{00B7} \(counts.out) out").font(.mono(12, relativeTo: .caption))
                        .foregroundStyle(Parchment.inkSoft).accessibilityIdentifier("hand-count")
                    Button { heldNames = nil; chosen = nil; replacing = nil; hand.close(); close() } label: { MiniLabel(title: "Close") }.buttonStyle(.plain).accessibilityIdentifier("hand-close")
                }
                // The chip sits in the field's fixed 48 pt box, above the keys at every text size and match count, so it appears,
                // changes and goes without moving a row or New envelope (no-layout-shift-under-pointer).
                HStack(spacing: 8) {
                    TextField("Type the card in hand", text: $query)
                        .textFieldStyle(.plain).font(.cochin(16, relativeTo: .body)).foregroundStyle(Parchment.ink)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done)
                        .accessibilityIdentifier("hand-query")
                        // The field fills the box's full height, so a tap on its top or bottom band reaches it.
                        .frame(minHeight: 48).contentShape(Rectangle()).focused($fieldFocused)
                        // A tap sets the query to the chosen name, which keeps the hold. Any other text is a keystroke: it ends the hold.
                        // A blank field ends the card. This is not debounced, so a fast clear and retype still ends it.
                        .onChange(of: query) { _, text in
                            if text != chosen { heldNames = nil; chosen = nil; replacing = nil }
                            if text.trimmingCharacters(in: .whitespaces).isEmpty { hand.endCard() }
                        }
                        // The typed text settles for 150 ms before it is read, so a name typed letter by letter is read once, not once
                        // per letter. Each read still applies in order (HandModel.type).
                        .task(id: query) {
                            try? await Task.sleep(for: .milliseconds(150))
                            guard !Task.isCancelled else { return }
                            let replaced = replacing
                            replacing = nil
                            try? await hand.type(query, replacing: replaced)
                            guard !Task.isCancelled else { return }
                            receipt = nil
                            shown = hand.hits.count == 1 ? hand.hits.first : nil
                        }
                    heldChip
                }
                .padding(.horizontal, 12).frame(minHeight: 48)
                // The 12 pt side padding is not the field's, so a tap there focuses it.
                .contentShape(Rectangle()).onTapGesture { fieldFocused = true }
                .background(Parchment.card, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
                // .contain keeps hand-query and hand-held-chip reachable as children of the box.
                .accessibilityElement(children: .contain).accessibilityIdentifier("hand-field")
                HStack {
                    Text("This envelope").font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.inkSoft)
                    Spacer(minLength: 8)
                    // The typed card belonged to the ended envelope: clearing it with its hold and shown envelope leaves the
                    // answer page on its empty state, and the query's .task then reads "" once, to hits = [].
                    Button { heldNames = nil; chosen = nil; replacing = nil; query = ""; shown = nil; hand.newEnvelope(); receipt = nil } label: { MiniLabel(title: "New Envelope") }
                        .buttonStyle(.plain).accessibilityIdentifier("hand-new-envelope")
                }
                if let e = hand.error {
                    Text(e).font(.cochin(13, relativeTo: .footnote)).foregroundStyle(Parchment.red).accessibilityIdentifier("hand-error")
                }
                matches
                if !hand.held.isEmpty { notice(id: "hand-held", title: "held", line: HeldName.boxLine(hand.held), foot: "Not checked in.") }
                if !hand.strays.isEmpty {
                    notice(id: "hand-strays", title: "Released, not checked in",
                           line: hand.strays.map(\.localizedCapitalized).joined(separator: ", "),
                           foot: hand.strays.count == 1 ? "It no longer decides an envelope." : "They no longer decide an envelope.")
                }
                if query.trimmingCharacters(in: .whitespaces).isEmpty, !dayPile.isEmpty { pileBox }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// The names the typed text matches, under their own heading, so a card you only released does not read as part of the
    /// envelope. The matches sit below the envelope row because no-layout-shift-under-pointer outranks mockup pose 2: a
    /// list above would lift New envelope from under the finger. The held and Released boxes sit below the matches too:
    /// a box above would push the only match under the keys, and a box that changes height on New envelope would move the
    /// button under the finger.
    /// A tap on a match holds the list: every row keeps its place until the next keystroke, so no row slides under the
    /// finger and the held box of a shared name does not rise into the freed space. The tapped row is bold with an
    /// accent bar; the others stay tappable in inkSoft, and a tap on one moves the mark. Every row has the same 10 pt leading
    /// inset, so the bar sits in a gutter and no label moves on a tap.
    /// Departs from: mockup pose 2 (matches above the envelope), and a list that collapses to the tapped row (default, not owner).
    @ViewBuilder private var matches: some View {
        let names = heldNames ?? hitNames
        if !names.isEmpty {
            micro("Matches").accessibilityAddTraits(.isHeader).accessibilityIdentifier("hand-matches-heading")
            ForEach(names, id: \.self) { name in
                let isChosen = name == chosen
                Button {
                    if heldNames == nil { heldNames = names }
                    // A second tap before the first one was read still replaces the card that was read.
                    replacing = HandModel.replacedByTap(pending: replacing, chosen: chosen, typed: query)
                    chosen = name
                    query = name
                } label: {
                    Text(name).font(.cochin(14, relativeTo: .body).weight(isChosen ? .bold : .regular))
                        .foregroundStyle(chosen == nil || isChosen ? Parchment.ink : Parchment.inkSoft)
                        .padding(.leading, 10)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .overlay(alignment: .leading) { if isChosen { Rectangle().fill(Parchment.accent).frame(width: 3) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("hand-hit:\(name)")
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
    }

    /// A short pointer to the held and Released boxes, which can sit under the keys (hand-held-box-under-keys). It shows
    /// while a card is held or released and is not a control. Manila, not the card colour, so it does not read as a button.
    /// Capped at xxxLarge: uncapped at the largest sizes it would fill the field and leave no room to type; the large-content
    /// viewer shows it large on a long press. The boxes below still scale in full.
    @ViewBuilder private var heldChip: some View {
        let released = hand.strays.count
        let text = [HeldName.chipText(hand.held), released == 0 ? "" : "\(released) released"]
            .filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
        if !text.isEmpty {
            let spoken = [hand.held.isEmpty ? nil : "Held: \(hand.held.map(\.label).joined(separator: ", ")).",
                          released == 0 ? nil : "Released: \(hand.strays.map(\.localizedCapitalized).joined(separator: ", ")).",
                          "Not checked in."].compactMap { $0 }.joined(separator: " ")
            Text(text).font(.mono(12, relativeTo: .caption)).lineLimit(1).fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(Parchment.manilaInk)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Parchment.manila, in: RoundedRectangle(cornerRadius: 5))
                .accessibilityLabel(spoken).accessibilityShowsLargeContentViewer()
                .accessibilityIdentifier("hand-held-chip")
        }
    }

    /// The manila advisory box (a card waiting, cards released): manilaInk on manila.
    private func notice(id: String, title: String, line: String, foot: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased()).font(.mono(10.5, relativeTo: .caption)).tracking(1.2)
            Text(line).font(.cochin(15, relativeTo: .body).weight(.bold))
            Text(foot).font(.cochin(12.5, relativeTo: .footnote))
        }
        .foregroundStyle(Parchment.manilaInk)
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Parchment.manila, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }

    /// Copies in and copies still owed, over every live package, whatever the stamped filter.
    private var counts: (inCount: Int, out: Int) {
        packages.liveRows.flatMap(\.items).reduce(into: (0, 0)) { sum, it in
            let got = min(packages.received[it.key] ?? 0, it.qty)
            sum = (sum.0 + got, sum.1 + it.qty - got)
        }
    }

    /// The card names still owed in the packages the typed text hits, to tap instead of typing the rest.
    private var hitNames: [String] {
        var seen = Set<String>()
        return hand.hits.compactMap { gk in packages.liveRows.first { $0.gk == gk } }.flatMap(\.items)
            .filter { (packages.received[$0.key] ?? 0) < $0.qty && HandModel.nameHolds($0.name, typed: query) }
            .map(\.name).filter { seen.insert($0).inserted }
    }

    // MARK: right page

    /// The system keys span both pages. The right page keeps SwiftUI's own keyboard avoidance, the house pattern of
    /// OrphanedView. The sender stays at the top of the page, the lines scroll under it, and the Post bar is pinned at the foot,
    /// above the keys. So Post and the sender are on the page at any scroll, and the lines keep the order sender, lines. The left
    /// page's content keeps its place: its scroll view only gets shorter, at offset 0 (no-layout-shift-under-pointer).
    private var rightPage: some View {
        VStack(spacing: 0) {
            if let pkg = envelopePkg { head(pkg) }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if pastTransit {
                        PastTransitPage(model: kit.transit, back: { pastTransit = false }, onChange: afterWrite)
                    } else {
                        answer
                        if !kit.transit.rows.isEmpty { transitBox }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 16).padding(.top, envelopePkg == nil ? 16 : 8)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { slotBar }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keysUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keysUp = false }
        // The line check-ins are on this page. Packages' own checkin-error sits under this screen. An overlay at the top, where the
        // keys never reach and the bar does not float, adds no row, so nothing moves under a finger (no-layout-shift-under-pointer).
        .overlay(alignment: .top) {
            if let e = packages.checkInError {
                Text(e).font(.cochin(13, relativeTo: .footnote)).foregroundStyle(Parchment.red).padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Parchment.paper)
                    .overlay(alignment: .bottom) { Rectangle().fill(Parchment.line).frame(height: 1) }
                    .accessibilityIdentifier("hand-checkin-error")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hand-answer")
    }

    /// The one envelope the answer page names, when it names one: the typed card has a single hit and the past-transit page is not up.
    private var envelopePkg: Package? {
        guard !pastTransit, hand.hits.count < 2 else { return nil }
        return shown.flatMap { gk in packages.liveRows.first { $0.gk == gk } }
    }

    @ViewBuilder private var answer: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if hand.hits.count >= 2 {
            tie
        } else if let pkg = shown.flatMap({ gk in packages.liveRows.first { $0.gk == gk } }) {
            lines(pkg)
        } else if trimmed.isEmpty {
            // Once one card is in today, the empty query shows the day's end; before that the start hint stays (item 79 a).
            if let failure = dayFailure {
                Text(failure).font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.red).accessibilityIdentifier("hand-day-error")
            } else if !dayPile.isEmpty, let nn = dayNotNormal {
                notNormalBox(nn)
            } else {
                Text("Type the card in hand. The envelope it came from shows here.")
                    .font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.inkSoft)
            }
        } else {
            Text("No open envelope holds \u{201C}\(trimmed)\u{201D}.").font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.inkSoft)
        }
    }

    /// Envelopes that tie. A tie has no first choice; the next card from the same envelope decides it.
    private var tie: some View {
        VStack(alignment: .leading, spacing: 8) {
            micro("\(hand.hits.count) envelopes hold this card")
            Text("Name the next card from this envelope to tell them apart. Nothing checks in until you post.")
                .font(.cochin(13, relativeTo: .footnote)).foregroundStyle(Parchment.inkSoft)
            ForEach(hand.hits.compactMap { gk in packages.liveRows.first { $0.gk == gk } }, id: \.gk) { pkg in
                VStack(alignment: .leading, spacing: 2) {
                    Text(pkg.seller).font(.cochin(15, relativeTo: .body).weight(.bold)).foregroundStyle(Parchment.ink)
                    Text("ordered \(pkg.date) \u{00B7} \(owed(pkg)) \(owed(pkg) == 1 ? "card" : "cards") out").font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft)
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Parchment.card, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("hand-tie")
    }

    private func owed(_ pkg: Package) -> Int {
        pkg.items.reduce(0) { $0 + max(0, $1.qty - (packages.received[$1.key] ?? 0)) }
    }

    /// The sender, pinned above the lines so "Post ... here" always names its envelope.
    /// From AX3 up the head draws the seller alone, so the lines keep room (owner item 105 a, 2026-11-19); the sender line and
    /// the order date move into the head's VoiceOver label. hand-who keeps the seller as its label for the UI tests, and its
    /// value (HandPostBar.headValue) carries the rest, so one VoiceOver stop reads "seller, the sender, ordered D" (the container label alone is not a stop).
    /// "Still owed here" ends the order line (owner item 78 a), and the slim head speaks it in that value. From xxLarge it
    /// takes a row of its own under the date. The type size alone decides that, never the figure's width, so a check-in
    /// cannot change the head's height and move the lines (no-layout-shift-under-pointer).
    @ViewBuilder private func head(_ pkg: Package) -> some View {
        let slim = typeSize >= .accessibility3
        let pill = packages.pills[pkg.gk]
        let figure = HandPostBar.owedFigure(pill: pill, refundPill: packages.refundPills[pkg.gk], owed: owed(pkg))
        let stacked = typeSize >= .xxLarge
        let orderLine = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        let stack = VStack(alignment: .leading, spacing: 8) {
            if !slim { micro("It came from") }
            Text(pkg.seller).font(.cochin(22, relativeTo: .title2).weight(.bold)).foregroundStyle(Parchment.ink)
                .accessibilityIdentifier("hand-who")
                .accessibilityValue(slim ? HandPostBar.headValue(date: pkg.date, owed: figure) : "")
            if !slim {
                orderLine {
                    Text("ordered \(pkg.date)").font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft)
                    stillOwed(figure, complete: pill == nil).frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, slim ? 8 : 16).padding(.bottom, 8).frame(maxWidth: .infinity, alignment: .leading)
        .background(Parchment.paper)
        .overlay(alignment: .bottom) { Rectangle().fill(Parchment.line).frame(height: 1) }
        if slim {
            stack.accessibilityElement(children: .contain).accessibilityLabel(HandPostBar.headLabel(seller: pkg.seller, date: pkg.date))
        } else {
            stack
        }
    }

    /// The outstanding figure and its title, one VoiceOver stop.
    private func stillOwed(_ figure: String, complete: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(HandPostBar.owedTitle).font(.cochin(12, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft).lineLimit(1)
            Text(figure).font(.mono(11, relativeTo: .caption).weight(.bold))
                .foregroundStyle(complete ? Parchment.ink : Parchment.red).fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(HandPostBar.owedTitle).accessibilityValue(figure)
        .accessibilityIdentifier("hand-owed")
    }

    private func lines(_ pkg: Package) -> some View {
        VStack(spacing: 0) {
            ForEach(pkg.items, id: \.key) { item in line(item) }
        }
        .background(Parchment.card)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
    }

    /// One line of the envelope. The typed card's line takes an accent bar and the selected trait (owner item 77 a), done or
    /// not. The bar sits in ItemLine's 4 pt leading pad, 1 pt in so the card's border does not cover it, and no text moves.
    private func line(_ item: LedgerItem) -> some View {
        let isTyped = HandModel.nameHolds(item.name, typed: query)
        return ItemLine(
            state: LineState(got: packages.received[item.key] ?? 0, qty: item.qty), name: item.name, title: item.name,
            detail: packages.details[item.key] ?? "", price: item.price, readout: packages.readouts[item.key],
            checkInValue: packages.labels[item.key] ?? "", checkInID: "hand-checkin:\(item.key)",
            copyID: "hand-line:\(item.key)", key: item.key,
            onTap: {
                masthead.saving()
                await packages.tap(key: item.key)  // a failure shows in the model's checkInError
                await masthead.finished(failed: packages.checkInError != nil)
            },
            onStep: { delta in
                masthead.saving()
                await packages.step(key: item.key, by: delta)
                await masthead.finished(failed: packages.checkInError != nil)
            })
            .overlay(alignment: .leading) {
                if isTyped { Rectangle().fill(Parchment.accent).frame(width: 3).padding(.leading, 1) }
            }
            .accessibilityAddTraits(isTyped ? .isSelected : [])
    }

    /// The foot of the page: the Post offer for a held card, or after a Post its receipt. The receipt holds the offer's height
    /// until the next card or New envelope, so the lines do not grow into the slot under the finger that pressed it
    /// (no-layout-shift-under-pointer). One row, 53 pt with a title that fits one line at the cap (a long title wraps and grows the bar) (owner items 103 b and 104 a, 2026-11-19).
    @ViewBuilder private var slotBar: some View {
        if let pkg = envelopePkg {
            if let o = hand.offer, o.gk == pkg.gk, o.heldCopies > 0 {
                pinned(offerRow(o), id: "hand-offer-bar", children: .contain)
            } else if let r = receipt, r.offer.gk == pkg.gk {
                pinned(offerRow(r.offer).hidden().overlay(alignment: .leading) { receiptRow(r) }, id: "hand-receipt", children: .combine)
            }
        }
    }

    /// A hairline, the manila tint, and 4 pt above and below the 44 pt row: 1 + 4 + 44 + 4 = 53 pt. The text is capped at
    /// xxxLarge, so the bar holds 53 pt while the title fits one line at the cap (a long title wraps and grows the bar); the Post button's large-content viewer shows it large. With the keys up
    /// the page's own keyboard safe area already ends at their drawn top, so a pad of its own would lift the Post button off
    /// the keys. With the keys down it clears the floating tab bar. The id sits on the bar before that pad, so its frame is the 53 pt and not the tab-bar clearance.
    private func pinned(_ content: some View, id: String, children: AccessibilityChildBehavior) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Parchment.line).frame(height: 1)
            content.padding(.vertical, 4).padding(.horizontal, 16).frame(maxWidth: .infinity, alignment: .leading)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(Parchment.manila.opacity(0.5)).background(Parchment.paper)
        .accessibilityElement(children: children).accessibilityIdentifier(id)
        .padding(.bottom, keysUp ? 0 : (customBar ? DuoBarMetrics.height : 0))
    }

    /// Only for a held card. The button alone, full width: it checks in the offered copies, the typed card with them, and never
    /// runs by itself. The held sentence is not drawn; it opens the button's VoiceOver hint (HandPostBar.hint).
    private func offerRow(_ o: HandOffer) -> some View {
        let total = o.plan.reduce(0) { $0 + $1.take }
        let title = "Post \(total) Cards Here, \(o.heldCopies) Held"
        return Button { Task { await post() } } label: {
            MiniLabel(title: title, bold: true, text: Parchment.card, fill: Parchment.accent, border: Parchment.accent, wide: true)
        }
        .buttonStyle(.plain).accessibilityHint(HandPostBar.hint).accessibilityIdentifier("hand-post")
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityShowsLargeContentViewer { Text(title) }
    }

    /// What a Post left in the slot, on one row: "Posted." and the count, or "Not posted." and why. The long count can overrun
    /// the row at the capped size, so the second text alone is the fallback; the explicit label keeps both for VoiceOver.
    private func receiptRow(_ r: Receipt) -> some View {
        let tail = Text(r.line).font(r.refused ? .cochin(13, relativeTo: .footnote) : .mono(12, relativeTo: .caption))
            .foregroundStyle(r.refused ? Parchment.red : Parchment.manilaInk)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text(r.refused ? "Not posted." : "Posted.").font(.cochin(13, relativeTo: .footnote)).foregroundStyle(Parchment.ink)
                tail
            }
            tail
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(HandPostBar.receiptLabel(refused: r.refused, line: r.line))
    }

    private struct Receipt {
        let offer: HandOffer
        let line: String
        let refused: Bool
    }

    private func post() async {
        guard let o = hand.offer else { return }
        masthead.saving()
        do { try await hand.post() } catch {}  // the model shows the failure in hand.error
        let total = o.plan.reduce(0) { $0 + $1.take }
        let held = o.heldCopies
        // A saved Post ends the match hold, as a keystroke does; a failed save keeps the offer, so the rows stay with it.
        if hand.error == nil { heldNames = nil; chosen = nil }
        // A failed save keeps the offer, so its slot still holds the button and no receipt is stored.
        if hand.offer == nil {
            receipt = hand.error == nil
            ? Receipt(offer: o, line: "\(total) \(total == 1 ? "card" : "cards") checked in \u{00B7} \(held) \(held == 1 ? "was" : "were") held", refused: false)
            : Receipt(offer: o, line: "Type the card again to post.", refused: true)  // hand-error already says why; the Post button is gone
        }
        await afterWrite(failed: hand.error != nil)
    }

    /// A write has landed: Packages reads the new check-ins, the late list follows, and the figures and the slot after them.
    private func afterWrite(failed: Bool) async {
        try? await packages.load()
        await loadPast()
        // Tally and Orphaned too; a failed read marks the write failed, as StampSection.write does.
        var refreshed = true
        do { try await onChange() } catch { refreshed = false }
        await masthead.finished(failed: failed || !refreshed)
    }

    private var transitBox: some View {
        let rows = kit.transit.rows
        let closing = rows.filter { $0.tier == "deadline" }.count
        return HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Past 14 days: \(rows.count) envelope\(rows.count == 1 ? "" : "s")").font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.ink)
                if closing > 0 {
                    Text("\(closing) refund window closing").font(.cochin(12.5, relativeTo: .footnote)).foregroundStyle(Parchment.red)
                }
            }
            Spacer(minLength: 8)
            Button { pastTransit = true } label: { MiniLabel(title: "Open") }
                .buttonStyle(.plain).accessibilityLabel("Open past 14 days").accessibilityIdentifier("hand-past-transit-open")
        }
        .padding(12)
        .background(Parchment.card, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
    }

    /// The left page's read-out of the day: one row per envelope with a check-in today, copies in over copies ordered, red
    /// when short. Rows are not controls, 44 pt at least, so nothing tappable hides under the keys.
    private var pileBox: some View {
        let cards = dayPile.reduce(0) { $0 + $1.got }
        return VStack(alignment: .leading, spacing: 8) {
            micro("Today\u{2019}s pile \u{00B7} \(dayPile.count) envelope\(dayPile.count == 1 ? "" : "s") \u{00B7} \(cards) card\(cards == 1 ? "" : "s")", size: 11)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(dayPile.enumerated()), id: \.element.gk) { i, row in
                    if i > 0 { Rectangle().fill(Parchment.line).frame(height: 1) }
                    pileRow(row)
                }
            }
            .background(Parchment.card, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("hand-today-pile")
    }

    private func pileRow(_ row: HandDayRow) -> some View {
        let date = packages.liveRows.first { $0.gk == row.gk }?.date ?? ""
        return HStack(alignment: .center, spacing: 8) {
            // The order date sits inline after the seller, 8 pt off, as the mockup draws it (eod-empty).
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(row.seller).font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.ink)
                if !date.isEmpty { Text(date).font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft) }
            }
            Spacer(minLength: 8)
            Text("\(row.got)/\(row.qty)").font(.mono(12, relativeTo: .caption).weight(row.short ? .bold : .regular))
                .foregroundStyle(row.short ? Parchment.red : Parchment.green)
        }
        .padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.seller), \(date.isEmpty ? "" : "ordered \(date), ")\(row.got) of \(row.qty)\(row.short ? ", short" : "")")
        .accessibilityIdentifier("hand-today-row:\(row.gk)")
    }

    /// The right page's read-out of what is not normal: only the short envelopes, each naming its missing cards and what
    /// is left. No Open: a row has nothing to open (ux-control-earns-place). With nothing short and nothing past 14 days it
    /// says "All is well." (ux-all-is-well).
    private func notNormalBox(_ nn: HandNotNormal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            micro("Not normal today", size: 11).accessibilityAddTraits(.isHeader)
            if nn.rows.isEmpty {
                // Nothing short and something past 14 days, or that list unread: the header alone (and the past-14-days box below it).
                if nn.allWell {
                    Text(HandNotNormal.allWellText).font(.cochin(20, relativeTo: .title3).weight(.bold)).foregroundStyle(Parchment.green)
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(nn.rows.enumerated()), id: \.element.gk) { i, row in
                        if i > 0 { Rectangle().fill(Parchment.line).frame(height: 1) }
                        shortRow(row)
                    }
                }
                .background(Parchment.card, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
            }
            // The late list could not be read: its count is unknown, so the all-clear above stays out (ux-unknown-is-not-empty).
            if pastRead == .failed {
                Text("Could not read the last days.").font(.cochin(14, relativeTo: .body)).foregroundStyle(Parchment.red)
                    .accessibilityIdentifier("hand-past-error")
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("hand-not-normal")
    }

    private func shortRow(_ row: HandShortRow) -> some View {
        // The pill is the bundle's packagePill, "N left · $Y", the words Packages uses for the same figure.
        let left = packages.pills[row.gk] ?? "\(row.left) left"
        let pkg = packages.liveRows.first { $0.gk == row.gk }
        // Each missing card with its copies still owed, "1 Lightning Bolt": HandShortRow.owedLines is the one home.
        let detail = (pkg.map { [$0.date] } ?? []).filter { !$0.isEmpty } + [row.owedLines.joined(separator: ", "), left]
        return VStack(alignment: .leading, spacing: 2) {
            Text("\(row.seller) came \(row.left) short").font(.cochin(14, relativeTo: .body).weight(.bold)).foregroundStyle(Parchment.ink)
            Text(detail.joined(separator: " \u{00B7} ")).font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft)
        }
        .padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("hand-short-row:\(row.gk)")
    }

    private func micro(_ s: String, size: CGFloat = 10.5) -> some View {
        Text(s.uppercased()).font(.mono(size, relativeTo: .caption)).tracking(1.2).foregroundStyle(Parchment.inkSoft)
    }
}

/// The late mail, oldest last (duo-card-in-hand, mockup pose 4). Amber from 14 days, red from 30, both from the order date.
/// A stamp from the web's six kinds takes the row's flag away; the row keeps its place until the page reloads.
private struct PastTransitPage: View {
    let model: PastTransitModel
    let back: () -> Void
    let onChange: (Bool) async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Past 14 days").font(.cochin(22, relativeTo: .title2).weight(.bold)).foregroundStyle(Parchment.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button(action: back) { MiniLabel(title: "Back") }.buttonStyle(.plain).accessibilityIdentifier("past-transit-back")
            }
            let n = model.rows.count
            let parts = ["\(n) envelope\(n == 1 ? "" : "s")", model.owedCards.map { "\($0) card\($0 == 1 ? "" : "s")" },
                         model.owedValue, "oldest last"].compactMap { $0 }
            Text(parts.joined(separator: " \u{00B7} "))
                .font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.inkSoft).accessibilityIdentifier("past-transit-summary")
            ForEach(model.rows, id: \.gk) { row in PastTransitRowView(row: row, kinds: model.stampKinds, stamp: stamp, undo: undo) }
            Text("Days count from the order date. TCGplayer counts 30 days from the delivery estimate, so its window can close later.")
                .font(.cochin(12.5, relativeTo: .footnote)).foregroundStyle(Parchment.inkSoft)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("past-transit-page")
    }

    private func stamp(_ gk: String, _ kind: String) async {
        var failed = false
        do { try await model.stamp(gk, kind: kind) } catch { failed = true }
        await onChange(failed)
    }

    private func undo(_ gk: String) async {
        var failed = false
        do { try await model.undo(gk) } catch { failed = true }
        await onChange(failed)
    }
}

private struct PastTransitRowView: View {
    let row: PastTransitRow
    let kinds: [StampKind]
    let stamp: (String, String) async -> Void
    let undo: (String) async -> Void

    /// gkOf is "orderId::seller".
    private var seller: String { row.gk.components(separatedBy: "::").dropFirst().joined(separator: "::") }
    private var flag: Color { row.tier == "deadline" ? Parchment.red : Parchment.amber }
    private var stampLabel: String? { row.stamp.map { kind in kinds.first { $0.kind == kind }?.label ?? kind } }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(seller).font(.cochin(15, relativeTo: .body).weight(.bold)).foregroundStyle(Parchment.ink)
                Spacer(minLength: 8)
                Text("\(row.days) d").font(.mono(12, relativeTo: .caption).weight(.bold)).foregroundStyle(flag)
            }
            // A red row is past 30 days from the order date, so its claim-by date can already be past: it says only that the window is closing.
            Text(row.tier == "deadline" ? "refund window closing" : "claim by \(row.claimBy)")
                .font(.mono(11, relativeTo: .caption)).foregroundStyle(row.tier == "deadline" ? Parchment.red : Parchment.inkSoft)
            // The buttons and the stamp line share one 44pt slot, so a press changes no row height.
            HStack(spacing: 8) {
                if let label = stampLabel {
                    Text("Stamped \(label)").font(.cochin(13, relativeTo: .footnote)).foregroundStyle(Parchment.inkSoft)
                    Spacer(minLength: 8)
                    Button { Task { await undo(row.gk) } } label: { MiniLabel(title: "Undo") }.buttonStyle(.plain)
                } else {
                    ForEach(kinds.prefix(2), id: \.kind) { k in
                        Button { Task { await stamp(row.gk, k.kind) } } label: { MiniLabel(title: k.label) }.buttonStyle(.plain)
                    }
                    Menu {
                        ForEach(kinds.dropFirst(2), id: \.kind) { k in Button(k.label) { Task { await stamp(row.gk, k.kind) } } }
                    } label: { MiniLabel(title: "More") }
                    Spacer(minLength: 0)
                }
            }
            .frame(minHeight: 44)
        }
        .padding(12)
        .background(Parchment.card, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("past-transit-row:\(row.gk)")
    }
}
