import Foundation
import Network

// Deskflow's local status socket reports protocol-level state after TLS pairing.
final class SharingEngine {
    static let speeds = [1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0, 4.0]
    static func factor(_ value: Double) -> Double { speeds.contains(value) ? value : 2 }
    static func label(_ speed: Double) -> String { String(format: "%g×", speed) }
    private(set) var status = "未启动"
    private(set) var process: Process?
    private let socketDirectory: URL
    init(socketDirectory: URL = FileManager.default.temporaryDirectory) {
        self.socketDirectory = socketDirectory
    }
    private var channel: NWConnection?
    private var buffer = Data()
    private var restart: (() -> Void)?
    private var stopping = false
    var running: Bool { process != nil }

    func start(executable: URL, root: URL, speed: Double) throws {
        guard process == nil else { return }
        let task = Process()
        task.executableURL = executable
        task.arguments = ["server", "--settings", root.appendingPathComponent("Deskflow/Deskflow.conf").path]
        var env = ProcessInfo.processInfo.environment
        env["XDG_CONFIG_HOME"] = root.path
        env["XDG_STATE_HOME"] = root.path
        env["DESKFLOW_MOUSE_ADJUSTMENT"] = String(Self.factor(speed))
        task.environment = env
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        task.terminationHandler = { [weak self] child in
            DispatchQueue.main.async {
                guard let self, self.process === child else { return }
                self.channel?.cancel()
                self.channel = nil
                self.process = nil
                self.status = self.stopping ? "未启动" : "启动失败或已退出 · 检查权限"
                self.stopping = false
                let next = self.restart
                self.restart = nil
                next?()
            }
        }
        try task.run()
        process = task
        status = "正在启动"
        observe(task, attempt: 0)
    }

    func stop(then next: (() -> Void)? = nil) {
        restart = next
        guard let task = process, !stopping else { return }
        stopping = true
        status = next == nil ? "正在停止" : "正在重连"
        if task.isRunning { task.terminate() }
    }

    private func observe(_ task: Process, attempt: Int) {
        guard process === task, !stopping else { return }
        let path = socketDirectory.appendingPathComponent("deskflow-core").path
        let socket = NWConnection(to: .unix(path: path), using: .tcp)
        channel = socket
        buffer.removeAll()
        socket.stateUpdateHandler = { [weak self, weak socket] state in
            guard let self, let socket, self.channel === socket, self.process === task else { return }
            switch state {
            case .ready:
                self.status = "主控运行中"
                self.sendHello("1.27.0.0+081f6478", socket)
                self.receive(socket, task)
            case .waiting, .failed: self.retry(socket, task, attempt)
            default: break
            }
        }
        socket.start(queue: .main)
    }

    private func retry(_ socket: NWConnection, _ task: Process, _ attempt: Int) {
        guard channel === socket else { return }
        channel = nil
        socket.cancel()
        if attempt >= 8 { status = "运行中 · 状态暂不可用" }
        DispatchQueue.main.asyncAfter(deadline: .now() + (attempt < 8 ? 0.3 : 3)) { [weak self] in
            self?.observe(task, attempt: attempt + 1)
        }
    }

    private func sendHello(_ version: String, _ socket: NWConnection) {
        socket.send(content: Data("hello=\(version)\n".utf8), completion: .idempotent)
    }

    private func receive(_ socket: NWConnection, _ task: Process) {
        socket.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] chunk, _, done, error in
            guard let self, self.channel === socket, self.process === task else { return }
            if let chunk { self.buffer.append(chunk) }
            while let end = self.buffer.firstIndex(of: 10) {
                let line = String(decoding: self.buffer[..<end], as: UTF8.self)
                self.buffer.removeSubrange(...end)
                if line.hasPrefix("versionMismatch="), line.count < 100 {
                    self.sendHello(String(line.dropFirst("versionMismatch=".count)), socket)
                } else if line == "connectionState=Connected" || line == "connectedClients=Windows" {
                    self.status = "Windows 已连接"
                } else if ["connectionState=Listening", "connectionState=Disconnected", "connectedClients", "connectedClients="].contains(line) {
                    self.status = "等待 Windows 连接"
                }
            }
            if done || error != nil || self.buffer.count > 65536 { self.retry(socket, task, 0) }
            else { self.receive(socket, task) }
        }
    }
}
