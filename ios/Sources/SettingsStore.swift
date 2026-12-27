import Foundation
import Combine

final class SettingsStore: ObservableObject {
    @Published var name: String {
        didSet { save() }
    }

    @Published var ip: String {
        didSet { save() }
    }

    @Published var mac: String {
        didSet { save() }
    }

    @Published var port: Int {
        didSet { save() }
    }

    @Published var timeoutSeconds: Int {
        didSet { save() }
    }

    private enum Key: String {
        case name
        case ip
        case mac
        case port
        case timeoutSeconds
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.name = defaults.string(forKey: Key.name.rawValue) ?? "Desktop"
        self.ip = defaults.string(forKey: Key.ip.rawValue) ?? ""
        self.mac = defaults.string(forKey: Key.mac.rawValue) ?? ""
        self.port = defaults.object(forKey: Key.port.rawValue) as? Int ?? 47821
        self.timeoutSeconds = defaults.object(forKey: Key.timeoutSeconds.rawValue) as? Int ?? 180
    }

    private func save() {
        defaults.set(name, forKey: Key.name.rawValue)
        defaults.set(ip, forKey: Key.ip.rawValue)
        defaults.set(mac, forKey: Key.mac.rawValue)
        defaults.set(port, forKey: Key.port.rawValue)
        defaults.set(timeoutSeconds, forKey: Key.timeoutSeconds.rawValue)
    }

    var isConfigured: Bool {
        isValidIP && parsedMAC != nil && port > 0 && port < 65536
    }

    var isValidIP: Bool {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { part in
            guard !part.isEmpty, let value = Int(String(part)), value <= 255 else { return false }
            return true
        }
    }

    var parsedMAC: [UInt8]? {
        var cleaned = ""
        for character in mac {
            if character.isHexDigit {
                cleaned.append(character)
            } else if character == ":" || character == "-" || character == " " {
                continue
            } else {
                return nil
            }
        }

        guard cleaned.count == 12 else { return nil }

        var bytes: [UInt8] = []
        bytes.reserveCapacity(6)
        var index = cleaned.startIndex
        while index < cleaned.endIndex {
            let next = cleaned.index(index, offsetBy: 2)
            guard let byte = UInt8(cleaned[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        return bytes
    }
}
