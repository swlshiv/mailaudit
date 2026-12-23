import Foundation

/// The sync states a UI test asks for beside a status (SyncAdvisoryUITests). Debug only, and only on a seeded run:
/// a Release build reads none of them, and no run can touch the real photos.
enum UITestSync {
    static var noKey: Bool { has("-ManifestUITestSyncNoKey") }
    static var stale: Bool { has("-ManifestUITestSyncStale") }
    static var photosUnreadable: Bool { has("-ManifestUITestPhotosUnreadable") }

    private static func has(_ flag: String) -> Bool {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        return a.contains(flag) && a.contains("-ManifestUITestSeed")
        #else
        return false
        #endif
    }
}

/// -ManifestUITestSyncStatus <http status>: every request gets that status and an empty body, so the
/// real client, advisory and view run with no network. Nothing else uses this.
final class StatusURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var status = 200
    /// A status that sends no answer at all.
    static let silent = 0

    static func session(status: Int) -> URLSession {
        Self.status = status
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [StatusURLProtocol.self]
        return URLSession(configuration: cfg)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if Self.status == Self.silent { return }
        let head = HTTPURLResponse(url: request.url ?? URL(fileURLWithPath: "/"), statusCode: Self.status, httpVersion: "HTTP/1.1", headerFields: [:])!
        client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
