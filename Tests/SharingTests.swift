import Foundation

@main enum SharingTests {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        for ip in ["127.0.0.1","0.0.0.0","192.168.1.2\nport=1","172.32.0.1","8.8.8.8","10.1.2.256"] {
            precondition(!SharingProfile.isLAN(ip))
        }
        let directory = root.appendingPathComponent("Deskflow")
        let trust = directory.appendingPathComponent("trust.fixture")
        for (edge, back) in [(ScreenEdge.right,"left"),(.left,"right"),(.up,"down"),(.down,"up")] {
            for clip in [true,false] {
                try SharingProfile(edge: edge, clipboard: clip, address: "192.168.1.2").prepare(in: root)
                let settings = try String(contentsOf: directory.appendingPathComponent("Deskflow.conf"))
                let layout = try String(contentsOf: directory.appendingPathComponent("layout.conf"))
                for value in ["[computer_Mac]", "[computer_Windows]", "checkPeerFingerprints=true",
                              "interface=192.168.1.2", "tlsEnabled=true", "enableClipboard=\(clip)"] {
                    precondition(settings.contains(value))
                }
                precondition(layout.contains("\(back) = Mac") && layout.contains("\(edge.rawValue) = Windows"))
                precondition(layout.contains("switchToScreen(Mac)"))
                if FileManager.default.fileExists(atPath: trust.path) {
                    let saved = try String(contentsOf: trust)
                    precondition(saved == "existing")
                }
                try "existing".write(to: trust, atomically: true, encoding: .utf8)
            }
        }
        print("PASS: four layouts, clipboard, TLS, LAN binding, retained trust. LAN:", SharingProfile.addresses())
    }
}
