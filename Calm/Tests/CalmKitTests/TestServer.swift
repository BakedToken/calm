import Foundation
import Network

/// A tiny web server on this Mac, so the tests don't depend on the internet.
final class TestServer: @unchecked Sendable {
    struct Page {
        var body: String
        var headers: [String] = ["Content-Type: text/html; charset=utf-8"]
    }

    private let listener: NWListener
    private let pages: [String: Page]

    private init(_ pages: [String: Page]) throws {
        self.pages = pages
        listener = try NWListener(using: .tcp, on: .any)
    }

    static func start(_ html: [String: String], files: [String: Page] = [:]) async throws -> TestServer {
        let server = try TestServer(html.mapValues { Page(body: $0) }.merging(files) { _, file in file })
        try await server.listen()
        return server
    }

    func url(_ path: String) -> URL {
        URL(string: "http://127.0.0.1:\(listener.port!.rawValue)\(path)")!
    }

    private func listen() async throws {
        // Holds the server strongly, so it goes on answering after a test lets go of it.
        listener.newConnectionHandler = { self.answer($0) }
        try await withCheckedThrowingContinuation { (ready: CheckedContinuation<Void, any Error>) in
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    ready.resume()
                case .failed(let error):
                    listener.stateUpdateHandler = nil
                    ready.resume(throwing: error)
                default: break
                }
            }
            listener.start(queue: .global())
        }
    }

    private func answer(_ connection: NWConnection) {
        connection.start(queue: .global())
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [pages] data, _, _, _ in
            let request = String(decoding: data ?? Data(), as: UTF8.self)
            let path = request.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
            let page = pages[path]
            let body = Data((page?.body ?? "not found").utf8)
            var head = ["HTTP/1.1 \(page == nil ? "404 Not Found" : "200 OK")"] + (page?.headers ?? [])
            head += ["Content-Length: \(body.count)", "Connection: close", "", ""]
            let reply = Data(head.joined(separator: "\r\n").utf8) + body
            connection.send(content: reply, isComplete: true, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}
