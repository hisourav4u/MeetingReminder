import Foundation
import Network

// Starts a local HTTP server on a random port to capture the Google OAuth2 redirect.
class OAuthCallbackServer {
    private var listener: NWListener?
    private(set) var port: Int = 0
    var onCode: ((String) -> Void)?

    func start() async throws {
        let l = try NWListener(using: .tcp, on: .any)
        self.listener = l

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            var resumed = false
            l.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    self?.port = Int(l.port?.rawValue ?? 0)
                    if !resumed { resumed = true; cont.resume() }
                case .failed(let err):
                    if !resumed { resumed = true; cont.resume(throwing: err) }
                default:
                    break
                }
            }
            l.start(queue: .main)
        }

        l.newConnectionHandler = { [weak self] connection in
            connection.start(queue: .main)
            self?.receive(from: connection)
        }
    }

    private func receive(from connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            defer { connection.cancel() }
            guard let data = data,
                  let request = String(data: data, encoding: .utf8),
                  let firstLine = request.components(separatedBy: "\r\n").first else { return }

            let parts = firstLine.components(separatedBy: " ")
            guard parts.count >= 2,
                  let urlComponents = URLComponents(string: "http://localhost" + parts[1]),
                  let code = urlComponents.queryItems?.first(where: { $0.name == "code" })?.value
            else { return }

            let html = """
            <html><body style="font-family:sans-serif;text-align:center;padding-top:80px;">
            <h2>✅ Authorization successful!</h2>
            <p>You can close this tab and return to Meeting Reminder.</p>
            </body></html>
            """
            let response = "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: \(html.utf8.count)\r\nConnection: close\r\n\r\n\(html)"
            connection.send(content: response.data(using: .utf8), completion: .idempotent)

            self?.onCode?(code)
            self?.stop()
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }
}
