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

    /// Pushes the photos the ledger's live envelopes name.
    public func run(push sync: PhotoSync, ledger: LedgerStore) async {
        apply(push: await sync.push(referenced: ledger.photoIDs()))
    }
}
