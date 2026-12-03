import Foundation
import Observation

/// What the photo screens read from the last photo run: the lost set, the unreadable flag and the line.
/// The words come from PhotoNotice.
@MainActor @Observable
public final class PhotoRun {
    /// A known, readable push's lost ids. A pull never sets it.
    public private(set) var lost: Set<String> = []
    /// True when the last run could not read this device's photos. A pull sets it too, with no line of its own.
    public private(set) var unreadable = false
    public private(set) var message: String?
    /// True while a push call is out. PhotoSync names no direction, so a pull never sets it.
    public private(set) var pushing = false
    /// A push asked for while one is out: the running call makes one more pass (the web's photosAgain).
    private var again = false

    public init() {}

    /// An unknown list or an unreadable store names nothing lost, so an earlier set goes.
    public func apply(push r: PhotoSyncReport) {
        lost = r.known && !r.unreadable ? Set(r.lost) : []
        unreadable = r.unreadable
        message = PhotoNotice.pushLine(r)
    }

    /// A pull reports no lost photo: the Worker lacking a blob does not say that no device holds it.
    public func apply(pull r: PhotoSyncReport) {
        unreadable = r.unreadable
        message = PhotoNotice.pullLine(r)
    }

    /// Pushes the photos the ledger's live envelopes name. A call made while a push is out returns at once and marks
    /// one more pass, which the running call makes over the ledger as it is then, so a photo saved mid-push is not left
    /// for the next sync. The last pass's report is the one shown. A stopped pass ends the call and drops the queued one.
    public func run(push sync: PhotoSync, ledger: LedgerStore) async {
        guard !pushing else { again = true; return }
        pushing = true
        defer { pushing = false; again = false }
        var report: PhotoSyncReport
        repeat {
            again = false
            report = await sync.push(referenced: ledger.photoIDs())
            apply(push: report)
        } while again && !report.stopped  // a Stop starts no more, so it drops the queued pass
    }
}
