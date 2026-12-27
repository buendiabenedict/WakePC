import Foundation
import Darwin

enum NetworkInfo {
    static func primaryIPv4() -> (address: String, prefix: Int)? {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let first = interfaces else { return nil }
        defer { free(first) }

        var en0: (String, Int)?
        var fallback: (String, Int)?
        var current: UnsafeMutablePointer<ifaddrs>? = first

        while let node = current {
            let name = String(cString: node.pointee.ifa_name)
            if let addrPtr = node.pointee.ifa_addr,
               addrPtr.pointee.sa_family == sa_family_t(Darwin.AF_INET),
               let maskPtr = node.pointee.ifa_netmask,
               name != "lo0" {
                let addrIn = UnsafeMutablePointer<sockaddr_in>(OpaquePointer(addrPtr)).pointee
                let maskIn = UnsafeMutablePointer<sockaddr_in>(OpaquePointer(maskPtr)).pointee

                var addressBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                var maskBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                guard inet_ntop(Darwin.AF_INET, &addrIn.sin_addr, &addressBuffer, socklen_t(INET_ADDRSTRLEN)) != nil,
                      inet_ntop(Darwin.AF_INET, &maskIn.sin_addr, &maskBuffer, socklen_t(INET_ADDRSTRLEN)) != nil else {
                    current = node.pointee.ifa_next
                    continue
                }

                let value = (String(cString: addressBuffer), prefixLength(String(cString: maskBuffer)))
                if name == "en0" {
                    en0 = value
                } else if fallback == nil, !isTunnel(name), name != "cellarp" {
                    fallback = value
                }
            }
            current = node.pointee.ifa_next
        }

        return en0 ?? fallback
    }

    static func sameSubnet(pcIP: String, phoneIP: String, prefix: Int) -> Bool {
        guard let pc = ipv4ToUInt32(pcIP),
              let phone = ipv4ToUInt32(phoneIP),
              prefix > 0, prefix <= 32 else { return false }
        let mask = prefixMask(prefix)
        return (pc & mask) == (phone & mask)
    }

    static func directedBroadcast(phoneIP: String, prefix: Int) -> String? {
        guard let phone = ipv4ToUInt32(phoneIP), prefix > 0, prefix <= 32 else { return nil }
        let mask = prefixMask(prefix)
        let broadcast = phone | (~mask & 0xFFFFFFFF)
        return formatIPv4(broadcast)
    }

    private static func prefixLength(_ mask: String) -> Int {
        let parts = mask.split(separator: ".").compactMap { UInt32(String($0)) }
        guard parts.count == 4 else { return 0 }
        var value: UInt32 = 0
        for part in parts {
            guard part <= 255 else { return 0 }
            value = (value << 8) | part
        }
        var bits = 0
        var remaining = value
        while remaining != 0 {
            remaining &= remaining - 1
            bits += 1
        }
        return bits
    }

    private static func prefixMask(_ prefix: Int) -> UInt32 {
        guard prefix > 0, prefix < 32 else { return prefix == 32 ? 0xFFFFFFFF : 0 }
        return (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF
    }

    private static func ipv4ToUInt32(_ string: String) -> UInt32? {
        let parts = string.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var value: UInt32 = 0
        for part in parts {
            guard let octet = UInt32(String(part)), octet <= 255 else { return nil }
            value = (value << 8) | octet
        }
        return value
    }

    private static func formatIPv4(_ value: UInt32) -> String {
        "\(UInt8((value >> 24) & 0xFF)).\(UInt8((value >> 16) & 0xFF)).\(UInt8((value >> 8) & 0xFF)).\(UInt8(value & 0xFF))"
    }

    private static func isTunnel(_ name: String) -> Bool {
        name == "utun" || name == "ipsec0"
    }
}
