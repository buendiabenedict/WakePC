import Foundation
import Network

enum StatusClient {
    static func isOnline(ip: String, port: Int, timeout: TimeInterval = 2.5) async -> Bool {
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(port)) else { return false }

        let host: NWEndpoint.Host
        if let ipv4 = IPv4Address(ip) {
            host = .ipv4(ipv4)
        } else {
            host = .name(ip, nil)
        }

        return await withCheckedContinuation { continuation in
            let box = ResumeBox(continuation)
            let connection = NWConnection(host: host, port: nwPort, using: .tcp)
            let queue = DispatchQueue(label: "WakePCStatus")

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let request = Data("GET /status HTTP/1.1\r\nHost: \(ip)\r\nConnection: close\r\n\r\n".utf8)
                    connection.send(content: request, completion: .contentProcessed { _ in
                        connection.receive(minimumIncompleteLength: 1, maximumLength: 256) { data, _, _, error in
                            connection.cancel()
                            let text = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                            box.finish(text.contains("200") && error == nil)
                        }
                    })
                case .failed, .cancelled:
                    connection.cancel()
                    box.finish(false)
                default:
                    break
                }
            }

            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                connection.cancel()
                box.finish(false)
            }
        }
    }
}

private final class ResumeBox {
    private let continuation: CheckedContinuation<Bool, Never>
    private let lock = NSLock()
    private var finished = false

    init(_ continuation: CheckedContinuation<Bool, Never>) {
        self.continuation = continuation
    }

    func finish(_ value: Bool) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        finished = true
        continuation.resume(returning: value)
    }
}
