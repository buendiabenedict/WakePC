import Foundation

enum StatusClient {
    static func isOnline(ip: String, port: Int, timeout: TimeInterval = 5.0) async -> Bool {
        guard let url = URL(string: "http://\(ip):\(port)/status") else { return false }

        var request = URLRequest(url: url)
        request.timeoutInterval = timeout

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let httpResponse = response as? HTTPURLResponse {
                return httpResponse.statusCode == 200
            }
            return false
        } catch {
            return false
        }
    }
}
