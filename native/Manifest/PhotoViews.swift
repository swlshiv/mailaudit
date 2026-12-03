import ImageIO
import ManifestKit
import Observation
import PhotosUI
import SwiftUI

/// What the photo screens read, built once at boot. `epoch` goes up when a photo run may have stored or
/// sent blobs, so a tile that found no picture reads the store again (the web's photoEpoch).
@MainActor @Observable
final class PhotoKit {
    let store: PhotoStore
    let capture: PhotoCapture
    let run = PhotoRun()
    private(set) var epoch = 0
    /// True while this app's own push is on. PhotoSync names no direction, and a pull runs only inside a sync reply.
    var pushing: Bool { run.pushing }

    init(store: PhotoStore, capture: PhotoCapture) {
        self.store = store
        self.capture = capture
    }

    func pulled(_ report: PhotoSyncReport) {
        run.apply(pull: report)
        epoch += 1
    }

    /// pushPhotos in src/app.jsx: no referenced photo means no survey, so a device with none says nothing. A push of
    /// our own already out takes this call as one more queued pass (PhotoRun makes it). A pull-owned run is skipped:
    /// PhotoSync answers a call made while it runs with an empty report, which would read as an unknown list.
    func push(_ sync: PhotoSync, ledger: LedgerStore) async {
        guard run.pushing || !sync.running, !ledger.photoIDs().isEmpty else { return }
        let queued = run.pushing
        await run.run(push: sync, ledger: ledger)
        if !queued { epoch += 1 }
    }
}

/// Decodes a stored blob to a picture no larger than `maxPixel` on its long edge. Nil when it does not decode.
private func decodePhoto(_ store: PhotoStore, _ id: String, maxPixel: Int) async -> CGImage? {
    guard let blob = try? await store.get(id: id),
          let src = CGImageSourceCreateWithData(blob.data as CFData, nil) else { return nil }
    let opts: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixel,
    ]
    return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
}

/// The envelope's photo tiles: 56pt squares (photo-thumbnails-and-viewer). A tap opens the viewer, and
/// focus comes back to the tile that opened it. With `onRemove` the strip is a draft's: each tile wears the web's
/// Remove mark, and the strip holds the room the marks' 44pt hit boxes need, because a scroll view takes no touch outside its frame.
struct PhotoStrip: View {
    let ids: [String]
    let store: PhotoStore
    let viewer: PhotoViewerModel
    var epoch = 0
    var onRemove: ((String) -> Void)?
    /// The envelope's creation time and the ids no device holds: a Lost tile only for a card past its grace. nil: never lost (a draft).
    var createdAt: Double?
    var lost: Set<String> = []
    @AccessibilityFocusState private var focusedTile: String?

    private var removable: Bool { onRemove != nil }
    /// Mark centre sits 5pt in from the tile's top right corner; its 44pt box reaches 17pt past the tile on both edges.
    private static let reach: CGFloat = 17
    /// The room kept on the top and trailing edges for that reach, rounded up to the 4pt grid.
    private static let room: CGFloat = 20

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: removable ? Self.room : 8) {
                ForEach(ids, id: \.self) { id in
                    ZStack(alignment: .topTrailing) {
                        PhotoTile(id: id, store: store, viewer: viewer, epoch: epoch, createdAt: createdAt, lost: lost)
                            .accessibilityFocused($focusedTile, equals: id)
                        if let onRemove {
                            Button { onRemove(id) } label: {
                                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Parchment.red)
                                    .frame(width: 22, height: 22)
                                    .background(Parchment.card, in: Circle())
                                    .overlay(Circle().strokeBorder(Parchment.line, lineWidth: 1))
                                    .frame(width: 44, height: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: Self.reach, y: -Self.reach)
                            .accessibilityLabel("Remove photo")
                            .accessibilityIdentifier("orphaned-photo-remove:\(id)")
                        }
                    }
                }
            }
            .padding(.top, removable ? Self.room : 0)
            .padding(.trailing, removable ? Self.room : 0)
        }
        .frame(height: removable ? 76 : 56)
        .onChange(of: viewer.focus) { _, focus in
            if case .thumbnail(let id) = focus { focusedTile = id }
        }
    }
}

private struct PhotoTile: View {
    let id: String
    let store: PhotoStore
    let viewer: PhotoViewerModel
    let epoch: Int
    let createdAt: Double?
    let lost: Set<String>
    @State private var image: CGImage?
    /// The first read has ended, so a missing picture is a fact and not a tile still loading.
    @State private var read = false

    private var showsLost: Bool {
        guard read, let createdAt else { return false }
        return PhotoNotice.showsLost(id: id, createdAt: createdAt, now: Date().timeIntervalSince1970 * 1000, lost: lost, held: image != nil)
    }

    var body: some View {
        Group {
            if showsLost {
                // Not a button: it takes no tap, and its name is the whole sentence.
                Text("Lost").font(.mono(11, relativeTo: .caption)).foregroundStyle(Parchment.manilaInk)
                    .frame(width: 56, height: 56)
                    .background(Parchment.manila, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(PhotoNotice.lostSays)
                    .accessibilityAddTraits(.isImage)
                    .accessibilityIdentifier("photo-lost:\(id)")
            } else {
                Button {
                    viewer.open(id, hasImage: image != nil)
                } label: {
                    Group {
                        if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } else { Parchment.manila }
                    }
                    .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Parchment.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("View photo")
                .accessibilityIdentifier("photo-tile:\(id)")
            }
        }
        .task(id: "\(id)|\(epoch)") {
            // A failed read keeps the picture it already has: the epoch turns over on every run.
            if let found = await decodePhoto(store, id, maxPixel: 112) { image = found }
            read = true
        }
    }
}

/// The full-screen modal viewer. A tap or Escape closes it. The picture is the only thing to reach.
struct PhotoViewer: View {
    let viewer: PhotoViewerModel
    let store: PhotoStore
    @State private var image: CGImage?
    @AccessibilityFocusState private var onViewer: Bool

    var body: some View {
        if let id = viewer.shown {
            ZStack {
                Parchment.scrim.ignoresSafeArea()
                if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 8)).padding(16)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { viewer.dismiss() }
            .onKeyPress(.escape) { viewer.handle(.escape); return .handled }
            .onKeyPress(.tab) { viewer.handle(.tab); return .handled }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Label photo")
            .accessibilityAddTraits([.isModal, .isImage, .isButton])
            .accessibilityHint("Closes the photo")
            .accessibilityAction(.escape) { viewer.handle(.escape) }
            .accessibilityFocused($onViewer)
            .focusable()
            .task(id: id) {
                // The state outlives the overlay: clear it so a second open never shows the previous label while it decodes.
                image = nil
                let found = await decodePhoto(store, id, maxPixel: PhotoDownscale.maxEdge)
                if !Task.isCancelled { image = found }
            }
            .onAppear { onViewer = true }
            .onDisappear { image = nil }
            .accessibilityIdentifier("photo-viewer")
        }
    }
}

/// The photo upload line and its Stop control (native-build-lanes, N10). The row keeps its height, so
/// starting a run moves nothing (no-layout-shift-under-pointer).
struct PhotoSyncBar: View {
    let sync: PhotoSync
    /// The web's dir: a push is Sending, a pull Fetching.
    var sending = true

    var body: some View {
        HStack {
            if sync.running, let p = sync.progress {
                Text("\(sending ? "Sending" : "Fetching") photos \(p.done) of \(p.total)")
                    .font(.mono(10.5, relativeTo: .caption)).tracking(0.08 * 10.5).textCase(.uppercase)
                    .foregroundStyle(Parchment.inkSoft).monospacedDigit()
                Spacer()
                Button { sync.stop() } label: { MiniLabel(title: "Stop") }
                    .buttonStyle(.plain).accessibilityIdentifier("photo-stop")
            }
        }
        .frame(minHeight: 44)
    }
}

/// The last photo run's line: manila, as the web's photoMsg and the advisory line are.
struct PhotoMessage: View {
    let text: String

    var body: some View {
        Text(text).font(.cochin(13.5, relativeTo: .footnote)).lineSpacing(3).foregroundStyle(Parchment.manilaInk)
            .multilineTextAlignment(.leading)
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Parchment.manila, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityIdentifier("photo-message")
    }
}

/// The composer's "Photo of the label" control. A tap opens the camera (the web's `capture="environment"`), and a press and
/// hold shows Take Photo and Choose from Library. Where there is no camera, a tap opens the library, as a web file input does.
/// The label keeps its width while busy, so the control under the thumb does not move (no-layout-shift-under-pointer).
struct PhotoAddButton: View {
    let kit: PhotoKit
    let add: (String) -> Void
    @State private var busy = false
    @State private var camera = false
    @State private var library = false
    @State private var picked: PhotosPickerItem?
    private static let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)

    var body: some View {
        Menu {
            Button("Take Photo", systemImage: "camera") { camera = true }.disabled(!Self.hasCamera)
            Button("Choose from Library", systemImage: "photo.on.rectangle") { library = true }
        } label: {
            ZStack {
                MiniLabel(title: "Photo of the label").hidden()
                MiniLabel(title: busy ? "Adding\u{2026}" : "Photo of the label")
            }
            .opacity(busy ? 0.6 : 1)
        } primaryAction: {
            if Self.hasCamera { camera = true } else { library = true }
        }
        .menuStyle(.button).menuIndicator(.hidden)
        .disabled(busy)
        .accessibilityIdentifier("orphaned-photo-add")
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { data in
                camera = false
                if let data { Task { await stage { data } } }
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $library, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task { await stage { try? await item.loadTransferable(type: Data.self) } }
        }
    }

    /// A failure is swallowed, as the web's addPhoto does: the strip simply gains no tile.
    private func stage(_ data: () async -> Data?) async {
        busy = true
        defer { busy = false }
        guard let data = await data(), let id = try? await kit.capture.stage(data) else { return }
        add(id)
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    let done: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    @MainActor final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (Data?) -> Void
        init(done: @escaping (Data?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
