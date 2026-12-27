import Foundation

enum StatusClient {
    static func isOnline(ip: String, port: Int, timeout: TimeInterval = 10.0) async -> Bool {
        guard let url = URL(string: "http://\(ip):\(port)/status") else { return false }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        let session = URLSession(configuration: config)

        do {
            let (_, response) = try await session.data(from: url)
            if let httpResponse = response as? HTTPURLResponse {
                return httpResponse.statusCode == 200
            }
            return false
        } catch {
            return false
        }
    }
}
