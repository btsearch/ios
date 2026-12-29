import Foundation
import Synchronization
@testable import towerbird

final class StubURLProtocol: URLProtocol {
    typealias Answer = (status: Int, body: String)
    typealias Handler = @Sendable (_ form: [String: String]) -> Answer?
    typealias RequestHandler = @Sendable (_ request: URLRequest, _ form: [String: String]) -> Answer?

    private static let handlers = Mutex<[String: RequestHandler]>([:])

    static func session(for server: Server, handler: @escaping Handler) -> URLSession {
        URLSession(configuration: configuration(for: server) { _, form in handler(form) })
    }

    static func configuration(for server: Server, handler: @escaping RequestHandler) -> URLSessionConfiguration {
        handlers.withLock { $0[server.host] = handler }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return configuration
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host(), let handler = Self.handlers.withLock({ $0[host] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }
        let sent = request
        let form = Self.form(of: request)
        DispatchQueue.global().async { [self] in
            guard let (status, body) = handler(sent, form) else {
                client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
                return
            }
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}

    private static func form(of request: URLRequest) -> [String: String] {
        var data = request.httpBody ?? Data()
        if data.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: buffer.count)
                guard read > 0 else { break }
                data.append(buffer, count: read)
            }
        }
        var fields: [String: String] = [:]
        for pair in String(decoding: data, as: UTF8.self).split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map { String($0).removingPercentEncoding ?? String($0) }
            if parts.count == 2 { fields[parts[0]] = parts[1] }
        }
        return fields
    }
}
