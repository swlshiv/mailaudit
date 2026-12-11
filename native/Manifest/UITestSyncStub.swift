import Foundation

/// -ManifestUITestSyncStatus <http status>: every request gets that status and an empty body, so the
/// real client, advisory and view run with no network. Nothing else uses this.
final class StatusURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var status = 200

    static func session(status: Int) -> URLSession {
        Self.status = status
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [StatusURLProtocol.self]
        return URLSession(configuration: cfg)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let head = HTTPURLResponse(url: request.url ?? URL(fileURLWithPath: "/"), statusCode: Self.status, httpVersion: "HTTP/1.1", headerFields: [:])!
        client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

#if DEBUG
/// -ManifestUITestSyncStats <ms>: every request gets 200 after <ms>, with the ledger it was sent (a GET: the ledger the app
/// started with), rev 8 and the stats of one check-in added and one removed. The real client adopts it and has a merge
/// sentence. A GET answers 200, not 404: the seed holds no check-in, so a 404 would make the client POST nothing.
final class MergeStatsURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) private static var held = Data()
    nonisolated(unsafe) private static var delayMs = 0
    private var pending: DispatchWorkItem?

    static func session(holding ledger: [String: Any], delayMs: Int) -> URLSession {
        Self.held = (try? JSONSerialization.data(withJSONObject: ["ledger": ledger])) ?? Data()
        Self.delayMs = delayMs
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [MergeStatsURLProtocol.self]
        return URLSession(configuration: cfg)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        // Read now: the stream belongs to this call.
        let sent = Self.body(of: request) ?? Self.held
        let work = DispatchWorkItem { [weak self] in self?.answer(sent) }
        pending = work
        DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(Self.delayMs), execute: work)
    }

    override func stopLoading() { pending?.cancel() }

    private func answer(_ sent: Data) {
        var reply = (try? JSONSerialization.jsonObject(with: sent)) as? [String: Any] ?? [:]
        reply["rev"] = 8
        reply["stats"] = ["itemsAdded": 0, "checkInsAdded": 1, "envelopesAdded": 0, "stampsAdded": 0,
                          "checkInsRemoved": 1, "envelopesRemoved": 0, "stampsRemoved": 0]
        let head = HTTPURLResponse(url: request.url ?? URL(fileURLWithPath: "/"), statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!
        client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: (try? JSONSerialization.data(withJSONObject: reply)) ?? Data())
        client?.urlProtocolDidFinishLoading(self)
    }

    /// A URLProtocol gets the body as a stream, not as `httpBody`. nil for a GET.
    private static func body(of request: URLRequest) -> Data? {
        guard let stream = request.httpBodyStream else { return request.httpBody }
        stream.open()
        defer { stream.close() }
        var out = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = stream.read(&buffer, maxLength: buffer.count)
            if n <= 0 { break }
            out.append(buffer, count: n)
        }
        return out.isEmpty ? nil : out
    }
}
#endif
