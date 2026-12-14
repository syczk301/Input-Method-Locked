import AppKit

final class KeyboardSharing: NSObject {
    #if arch(x86_64)
    private let app = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/DeskflowIntel.app")
    #else
    private let app = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/Deskflow.app")
    #endif
    private let engine = SharingEngine()
    private var speed: Double { SharingEngine.factor(defaults.double(forKey: "WindowsPointerSpeed")) }
    private var core: URL { app.appendingPathComponent("Contents/MacOS/deskflow-core") }
    private let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("local.czk.inputlocker.prototype/Sharing")
    private let defaults = UserDefaults.standard
    private var session: NSRunningApplication?
    private var launching = false
    private var activeIP: String?
    private var running: Bool { engine.running || session?.isTerminated == false }
    private var installed: Bool { FileManager.default.isExecutableFile(atPath: core.path) }
    private var edge: ScreenEdge { ScreenEdge(rawValue: defaults.string(forKey: "SharingEdge") ?? "") ?? .right }
    private var clipboard: Bool { defaults.bool(forKey: "SharingClipboard") }
    private var selectedIP: String? {
        let addresses = SharingProfile.addresses()
        if let saved = defaults.string(forKey: "SharingAddress"), addresses.contains(saved) { return saved }
        return addresses.first
    }

    func addItems(to menu: NSMenu) {
        let status = session?.isTerminated == false ? "正在配对" : (launching ? "正在启动" : engine.status)
        menu.addItem(Branding.sectionHeader("跨设备控制", detail: status, symbol: "desktopcomputer", tint: .systemIndigo))
        func item(_ title: String, _ action: Selector?, _ icon: String? = nil, in parent: NSMenu) -> NSMenuItem {
            let row = NSMenuItem(title: title, action: action, keyEquivalent: "")
            row.target = self
            if let icon { row.image = Branding.menuSymbol(icon) }
            parent.addItem(row)
            return row
        }
        let locked = running || launching
        let title = running ? "结束键鼠共享" : (installed ? "启动键鼠共享…" : "获取 Deskflow…")
        _ = item(title, launching ? nil : #selector(toggle), "power", in: menu)
        if session?.isTerminated == false { _ = item("显示配对窗口…", #selector(showSession), "macwindow", in: menu) }
        let speeds = NSMenu()
        item("Windows 指针速度 · " + SharingEngine.label(speed), nil, "cursorarrow.motionlines", in: menu).submenu = speeds
        for value in SharingEngine.speeds {
            let row = item(SharingEngine.label(value) + (value == 1 ? "（原速）" : ""), launching ? nil : #selector(changeSpeed(_:)), in: speeds)
            row.representedObject = value
            row.state = value == speed ? .on : .off
        }
        let options = NSMenu()
        item("Windows 在\(edge.title)", nil, "rectangle.split.2x1", in: menu).submenu = options
        for side in ScreenEdge.allCases {
            let row = item(side.title, locked ? nil : #selector(changeEdge(_:)), in: options)
            row.representedObject = side.rawValue
            row.state = side == edge ? .on : .off
        }
        let ip = running ? activeIP : selectedIP
        let network = NSMenu()
        item(ip.map { "Mac 地址 · \($0)" } ?? "未找到局域网地址", nil, "network", in: menu).submenu = network
        for address in SharingProfile.addresses() {
            let row = item(address, locked ? nil : #selector(changeIP(_:)), in: network)
            row.state = ip == address ? .on : .off
        }
        if let ip {
            item("复制 Mac 地址", #selector(copyIP(_:)), in: network).representedObject = ip
        }
        item("共享剪贴板", locked ? nil : #selector(toggleClipboard), "doc.on.clipboard", in: menu).state = clipboard ? .on : .off
        _ = item("连接 Windows…", #selector(guide), "questionmark.circle", in: menu)
    }

    @objc private func changeSpeed(_ row: NSMenuItem) {
        guard let value = row.representedObject as? Double, value != speed else { return }
        defaults.set(value, forKey: "WindowsPointerSpeed")
        if engine.running { engine.stop { [weak self] in self?.toggle() } }
    }

    func resumeIfRequested() {
        if CommandLine.arguments.contains("--resume-sharing") || defaults.bool(forKey: "SharingWasRunning") {
            toggle()
        }
    }

    @objc private func changeEdge(_ row: NSMenuItem) { defaults.set(row.representedObject, forKey: "SharingEdge") }
    @objc private func changeIP(_ row: NSMenuItem) { defaults.set(row.title, forKey: "SharingAddress") }
    @objc private func toggleClipboard() { defaults.set(!clipboard, forKey: "SharingClipboard") }
    @objc private func copyIP(_ row: NSMenuItem) {
        guard let ip = row.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ip, forType: .string)
    }
    @objc private func showSession() { session?.activate(options: [.activateAllWindows]) }
    func stop() {
        engine.stop()
        session?.terminate()
    }

    private func message(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func toggle() {
        if running { defaults.set(false, forKey: "SharingWasRunning"); stop(); return }
        guard !launching else { return }
        #if arch(arm64)
        guard #available(macOS 14, *) else {
            message("键鼠共享需要 macOS 14 或更高版本", "输入法和滚动设置仍可使用。")
            return
        }
        #endif
        guard installed else {
            NSWorkspace.shared.open(URL(string: "https://github.com/deskflow/deskflow/releases/tag/v1.27.0")!)
            return
        }
        guard let address = selectedIP else {
            message("未找到局域网地址", "请将 Mac 和 Windows 接入同一个 Wi-Fi 或有线局域网。")
            return
        }
        if let id = Bundle(url: app)?.bundleIdentifier,
           !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty {
            message("Deskflow 已在运行", "请先完全退出单独打开的 Deskflow，再从这里启动共享。")
            return
        }
        do {
            try SharingProfile(edge: edge, clipboard: clipboard, address: address).prepare(in: root)
        } catch {
            message("无法保存共享设置", error.localizedDescription)
            return
        }
        let tls = root.appendingPathComponent("Deskflow/tls")
        let trust = tls.appendingPathComponent("trusted-clients")
        if FileManager.default.fileExists(atPath: tls.appendingPathComponent("deskflow.pem").path),
           let peers = try? String(contentsOf: trust, encoding: .utf8), peers.contains("v2:sha256:") {
            do {
                try engine.start(executable: core, root: root, speed: speed)
                activeIP = address
                defaults.set(true, forKey: "SharingWasRunning")
            } catch { message("无法启动键鼠共享", error.localizedDescription) }
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.environment = ["DESKFLOW_MOUSE_ADJUSTMENT": String(speed), "XDG_CONFIG_HOME": root.path, "XDG_STATE_HOME": root.path]
        launching = true
        NSWorkspace.shared.openApplication(at: app, configuration: config) { [weak self] instance, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.launching = false
                self.session = instance
                self.activeIP = address
                if let error { self.message("无法启动 Deskflow", error.localizedDescription) }
            }
        }
    }

    @objc private func guide() {
        let ip = (running ? activeIP : selectedIP) ?? "请先连接局域网"
        let alert = NSAlert()
        alert.messageText = "从 Mac 控制 Windows"
        alert.informativeText = """
        1. 启动键鼠共享。首次连接按提示完成授权和配对，之后由本菜单直接管理。

        2. 在 Windows 安装 Deskflow 1.27.0，选择客户端，将设备名设为 Windows，服务器填 \(ip)，端口 24800。

        3. 两端核对证书指纹后信任。将鼠标移出 Mac 屏幕\(edge.title)即可切换，按 ⌃⌥Esc 返回。

        调整指针速度时会短暂重连。更改位置或剪贴板前先结束共享。切换网络后请重新启动共享并更新客户端地址。
        """
        alert.addButton(withTitle: "完成")
        alert.addButton(withTitle: "打开下载页")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(URL(string: "https://github.com/deskflow/deskflow/releases/tag/v1.27.0")!)
        }
    }
}
