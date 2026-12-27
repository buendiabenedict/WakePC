import Foundation

enum WakeTargets {
    static func destinations(pcIP: String, phoneIP: String, prefix: Int) -> [String] {
        var result: [String] = []
        if NetworkInfo.sameSubnet(pcIP: pcIP, phoneIP: phoneIP, prefix: prefix),
           let broadcast = NetworkInfo.directedBroadcast(phoneIP: phoneIP, prefix: prefix) {
            result.append(broadcast)
        }
        result.append("255.255.255.255")
        if !result.contains(pcIP) {
            result.append(pcIP)
        }
        return result
    }
}
