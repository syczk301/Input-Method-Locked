import Foundation
import Darwin

enum ScreenEdge: String, CaseIterable {
    case left, right, up, down
    var title: String {
        switch self {
        case .left: return "左侧"
        case .right: return "右侧"
        case .up: return "上方"
        case .down: return "下方"
        }
    }
    var opposite: ScreenEdge {
        switch self {
        case .left: return .right
        case .right: return .left
        case .up: return .down
        case .down: return .up
        }
    }
}

struct SharingProfile {
    let edge: ScreenEdge
    let clipboard: Bool
    let address: String

    static func isLAN(_ ip: String) -> Bool {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard parts.count == 4, parts.map({ String($0) }).joined(separator: ".") == ip else { return false }
        return parts[0] == 10 || (parts[0] == 192 && parts[1] == 168)
            || (parts[0] == 172 && (16...31).contains(parts[1]))
    }

    static func addresses() -> [String] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [] }
        defer { freeifaddrs(first) }
        var result = Set<String>()
        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let item = entry.pointee
            guard let addr = item.ifa_addr, Int32(addr.pointee.sa_family) == AF_INET,
                  item.ifa_flags & UInt32(IFF_UP) != 0, String(cString: item.ifa_name).hasPrefix("en") else { continue }
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &buffer, socklen_t(buffer.count), nil, 0, NI_NUMERICHOST) == 0 {
                let ip = String(cString: buffer)
                if isLAN(ip) { result.insert(ip) }
            }
        }
        return result.sorted()
    }

    var links: String {
        """
        section: links
            Mac:
                \(edge.rawValue) = Windows
            Windows:
                \(edge.opposite.rawValue) = Mac
        end
        section: options
            keystroke(control+alt+Escape) = switchToScreen(Mac)
        end

        """
    }

    // Deskflow 1.27 reads computer names from QSettings, not the links file.
    func prepare(in root: URL) throws {
        guard Self.isLAN(address) else { throw CocoaError(.fileWriteInvalidFileName) }
        let folder = root.appendingPathComponent("Deskflow")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let layout = folder.appendingPathComponent("layout.conf")
        let config = folder.appendingPathComponent("Deskflow.conf")
        let ini = """
        [core]
        computerName=Mac
        coreMode=2
        processMode=1
        interface=\(address)
        port=24800

        [computer_Mac]
        name=Mac

        [computer_Windows]
        name=Windows

        [server]
        externalConfig=true
        externalConfigFile=\(layout.path)
        enableClipboard=\(clipboard)
        clipboardSize=1024

        [security]
        tlsEnabled=true
        checkPeerFingerprints=true

        [gui]
        startCoreWithGui=true
        closeToTray=true

        """
        // Preserve preferences written by the pairing UI in the dedicated profile.
        var output = ini
        if FileManager.default.fileExists(atPath: config.path) {
            let previous = try String(contentsOf: config, encoding: .utf8)
            var section = ""
            var extras = [String: [String]]()
            for line in previous.components(separatedBy: .newlines) {
                if line.hasPrefix("[") { section = line; continue }
                guard let key = line.split(separator: "=", maxSplits: 1).first else { continue }
                if section == "[gui]" && ["enableUpdateCheck", "shownFirstConnectedMessage", "shownServerFirstStartMessage", "logExpanded"].contains(String(key)) {
                    extras[section, default: []].append(line)
                }
            }
            for (heading, values) in extras {
                output = output.replacingOccurrences(of: heading, with: ([heading] + values).joined(separator: "\n"))
            }
        }
        try links.write(to: layout, atomically: true, encoding: .utf8)
        try output.write(to: config, atomically: true, encoding: .utf8)
    }
}
