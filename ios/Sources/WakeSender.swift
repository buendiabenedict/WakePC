import Foundation
import Darwin

enum WakeSender {
    static func send(mac: [UInt8], host: String, port: Int) -> Bool {
        guard mac.count == 6 else { return false }
        let udpPort = UInt16(port)

        var packet = [UInt8](repeating: 0xFF, count: 6)
        for _ in 0..<16 {
            packet.append(contentsOf: mac)
        }

        return send(packet: packet, host: host, port: udpPort)
    }

    private static func send(packet: [UInt8], host: String, port: UInt16) -> Bool {
        let fileDescriptor = Darwin.socket(Darwin.AF_INET, Darwin.SOCK_DGRAM, 0)
        guard fileDescriptor >= 0 else { return false }
        defer { Darwin.close(fileDescriptor) }

        var broadcast: Int32 = 1
        let optionResult = Darwin.setsockopt(fileDescriptor, Darwin.SOL_SOCKET, Darwin.SO_BROADCAST, &broadcast, socklen_t(MemoryLayout<Int32>.size))
        guard optionResult == 0 else { return false }

        var address = sockaddr_in()
        address.sin_family = sa_family_t(Darwin.AF_INET)
        address.sin_port = port.bigEndian
        let rawAddress = inet_addr(host)
        guard rawAddress != 0xFFFFFFFF else { return false }
        address.sin_addr.s_addr = rawAddress

        let addressSize = socklen_t(MemoryLayout<sockaddr_in>.size)
        let sent = packet.withUnsafeBytes { buffer -> Int in
            guard let base = buffer.baseAddress else { return -1 }
            return withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                    Darwin.sendto(fileDescriptor, base, packet.count, 0, sockaddrPointer, addressSize)
                }
            }
        }

        return sent == packet.count
    }
}
