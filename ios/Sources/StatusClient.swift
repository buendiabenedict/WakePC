import Foundation
import Darwin

enum StatusClient {
    static func isOnline(ip: String, port: Int, timeout: TimeInterval = 5.0) async -> Bool {
        let fd = Darwin.socket(Darwin.AF_INET, Darwin.SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { Darwin.close(fd) }

        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(Darwin.AF_INET)
        addr.sin_port = UInt16(port).bigEndian
        let raw = inet_addr(ip)
        guard raw != 0xFFFFFFFF else { return false }
        addr.sin_addr.s_addr = raw

        // Set non-blocking
        let flags = Darwin.fcntl(fd, Darwin.F_GETFL, 0)
        guard flags >= 0 else { return false }
        guard Darwin.fcntl(fd, Darwin.F_SETFL, flags | Darwin.O_NONBLOCK) == 0 else { return false }

        let result = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        if result == 0 { return true }
        guard errno == EINPROGRESS else { return false }

        // Use poll to wait for connection
        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let pollResult = Darwin.poll(&pfd, 1, Int32(timeout * 1000))
        guard pollResult > 0 else { return false }

        // Check if connected
        var soError: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        guard Darwin.getsockopt(fd, Darwin.SOL_SOCKET, Darwin.SO_ERROR, &soError, &len) == 0 else { return false }
        return soError == 0
    }
}
