import ManifestKit
import SwiftUI

/// The system tab bar, four tabs left to right (phone-nav-is-bottom-bar).
/// Ledger holds Sync, History, Backup and Reset.
struct RootView: View {
    let model: PackagesModel?
    let orphaned: OrphanedModel?
    let tally: TallyModel?
    let masthead: MastheadModel?
    let store: LedgerStore?
    let options: ViewOptions
    let sync: SyncClient?
    let versions: VersionsModel?
    let recent: RecentModel?
    let onLedgerChange: () async -> Void
    let failure: String?
    let notice: String?
    let handKit: HandKit?
    let photos: PhotoKit?
    let width: CGFloat?

    private enum Tab { case ledger, orphaned, tally, packages }
    @State private var tab = RootView.startTab
    /// -ManifestUITestTab ledger|orphaned|tally|packages: the tab the run opens on, for the cloud screen check (scripts/screen-check.sh).
    /// Absent or unknown: Packages, the working view (src/app.jsx `view` state). `tab` drives the Duo spine too, so the Duo-open layout opens on the same tab.
    private static var startTab: Tab {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ManifestUITestTab"), i + 1 < a.count else { return .packages }
        switch a[i + 1] {
        case "ledger": return .ledger
        case "orphaned": return .orphaned
        case "tally": return .tally
        default: return .packages
        }
    }
    /// The Ledger tab's Sync panel. The advisory line on a working screen opens it (ruled-head-one-advisory-entrance).
    @State private var syncOpen = false
    @State private var viewer = PhotoViewerModel()
    /// The Canceled page, a page of the Ledger tab. Any change of tab leaves it (src/app.jsx `canceledOpen`).
    @State private var canceledOpen = false

    /// A press on the Ledger tab while it is current leaves the Canceled page too. The open Duo's bar reports it here.
    private var selection: Binding<Tab> {
        Binding(get: { tab }, set: {
            if $0 == .ledger, tab == .ledger { canceledOpen = false }
            // Before the tab draws, so the Recent row does not appear late and move History.
            if $0 == .ledger, tab != .ledger { try? recent?.enterTab() }
            tab = $0
        })
    }

    private func showSync() {
        syncOpen = true
        selection.wrappedValue = .ledger
    }

    var body: some View {
        TabView(selection: selection) {
            LedgerTab(masthead: masthead, store: store, versions: versions, recent: recent, options: options, hasItems: model?.hasItems ?? false,
                      sync: sync, photos: photos, syncOpen: $syncOpen, canceledOpen: $canceledOpen, onLedgerChange: onLedgerChange)
                .tabItem { Label("Ledger", systemImage: "gearshape") }.tag(Tab.ledger)
            Group {
                if let orphaned, let masthead {
                    OrphanedView(model: orphaned, masthead: masthead, sync: sync, photos: photos, viewer: viewer, openSync: showSync, onChange: {
                        // The write has landed: Packages reads the new check-ins, and the figures, the Orphaned line and the slot follow.
                        masthead.saving()
                        try? await model?.load()
                        await masthead.finished(failed: orphaned.error != nil)
                    })
                } else { Placeholder(title: failure ?? "Opening the ledger") }
            }
            .parchmentPaper()
            .tabItem { Label("Orphaned", systemImage: "envelope") }
            .tag(Tab.orphaned)
            .badge(orphaned?.badgeCount ?? 0)
            Group {
                if let tally, let masthead { TallyView(model: tally, masthead: masthead, sync: sync, openSync: showSync) } else { Placeholder(title: failure ?? "Opening the ledger") }
            }
            .parchmentPaper()
            .tabItem { Label("Tally", systemImage: "number") }
            .tag(Tab.tally)
            Group {
                if let model, let masthead { PackagesTab(model: model, masthead: masthead, sync: sync, openSync: showSync, notice: notice, kit: handKit, onChange: {
                        // A stamp changed which packages count: Tally and Orphaned read the ledger again (a-refund-leaves-every-count).
                        // Both reads run even if one fails, and a failure goes back to the write, which marks the save slot.
                        var readError: Error?
                        do { try await tally?.load() } catch { readError = error }
                        do { try await orphaned?.load() } catch { readError = error }
                        if let readError { throw readError }
                    })
                } else { Placeholder(title: failure ?? "Opening the ledger") }
            }
            .parchmentPaper()
            .tabItem { Label("Packages", systemImage: "shippingbox") }
            .tag(Tab.packages)
        }
        .frame(width: width)
        .tint(Parchment.accent)
        // A tab change ends the held Mark all Undo of both views (undo-removes-only-its-delta).
        .onChange(of: tab) { _, new in
            canceledOpen = false
            model?.endBulkUndo()
            tally?.endBulkUndo()
            if new == .packages { Task { try? await model?.catchUp() } }
        }
        .duoSpine(selection: selection, items: [
            .init(id: .ledger, title: "Ledger", symbol: "gearshape"), .init(id: .orphaned, title: "Orphaned", symbol: "envelope", badge: orphaned?.badgeCount ?? 0),
            .init(id: .tally, title: "Tally", symbol: "number"), .init(id: .packages, title: "Packages", symbol: "shippingbox"),
        ])
        .overlay { if let photos { PhotoViewer(viewer: viewer, store: photos.store) } }
        .environment(\.syncPanelOpen, syncOpen)
        .environment(\.photosUnreadable, photos?.run.unreadable ?? false)
    }
}

struct Placeholder: View {
    let title: String
    var body: some View {
        Text(title).font(.title2).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
