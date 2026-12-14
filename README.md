# 输入与滚动 · Input & Scroll

<img src="Resources/AppIcon-preview.png" width="96" alt="输入与滚动">

[下载 Mac 安装包](https://github.com/syczk301/Input-Method-Locked/releases/download/sparkle/InputMethodLocked-0.7.1.dmg) · [Windows x64 配套包](https://github.com/syczk301/Input-Method-Locked/releases/download/v0.7.1/Windows-x64.zip) · [所有版本](https://github.com/syczk301/Input-Method-Locked/releases)

在 Mac 菜单栏为每个 App 指定输入法，分别调整鼠标和触控板方向，或用一套键鼠控制同一局域网里的 Windows 电脑。

## 使用

1. 把「输入与滚动」拖入应用程序。可在设置中开启登录启动或检查更新。
2. 「输入法锁定」支持全局输入法和应用规则，包括跟随全局、不锁定、使用指定输入法。
3. 「鼠标与触控板」可选择自然、传统或跟随系统，鼠标平滑滚动可独立开关。
4. 「跨设备控制」默认关闭。启动后会通过局域网传输键鼠事件。剪贴板仅在启用后共享。请只与自己核对过指纹的设备配对。

「输入与滚动」0.7.1（构建 19）

- 新增「跨设备控制」。Mac 的鼠标移过屏幕边缘即可控制 Windows，键盘跟随指针。按 Control + Option + Esc 返回 Mac。
- 内置 Deskflow 1.27.0，已配对时由菜单栏应用直接管理后台核心。可调整 Windows 屏幕位置、选择 Mac 局域网地址，并按需开启剪贴板共享。
- Windows 指针速度默认 2 倍，提供 1～4 倍八个档位。切换速度时会短暂重连，Mac 指针和滚轮速度不受影响。
- 保留输入法规则、鼠标与触控板独立方向、平滑滚动和登录启动设置。

**安装**　Mac 下载 InputMethodLocked-0.7.1.dmg，已有 0.6.0 可在菜单中检查更新。系统要求 macOS 13+，Apple 芯片 Mac 的跨设备控制需要 macOS 14+。Intel 版本已核验架构，未在 Intel 真机试用。应用为 ad-hoc 签名，未经 Apple 公证。更新后若滚轮或共享不可用，请在隐私与安全中重新授权新版和内置 deskflow-core。

**Windows**　首次使用可下载 Windows-x64.zip，解压后阅读使用说明。已有 Deskflow 的用户保留原配置即可。客户端名称设为 Windows，服务器填 Mac 菜单中的地址，端口 24800。两端核对证书指纹后再信任。剪贴板共享默认关闭。

[Deskflow 1.27.0 上游项目和许可](https://github.com/deskflow/deskflow/tree/v1.27.0) · 对应源码随本次版本提供。自动更新 ZIP 和 appcast.xml 使用 Sparkle Ed25519 签名。

## 从源码构建

需要 Xcode 命令行工具。下载上游两种架构的 Deskflow 1.27.0，分别将应用路径传给 DESKFLOW_APP（arm64）和 DESKFLOW_INTEL_APP（x86_64），运行 bash build.sh。仅构建本机架构可设置 IML_ARCHS=arm64 或 IML_ARCHS=x86_64。打包使用 bash Scripts/package-dmg.sh --skip-build。更新签名流程见 [Sparkle 说明](tools/sparkle/README.md)。

运行 bash Scripts/test.sh、bash Scripts/test-scroll.sh 和 swiftc Sources/SharingProfile.swift Tests/SharingTests.swift -o build/sharing-tests，随后执行 build/sharing-tests。

## 许可

本仓库自有代码采用 [MIT](LICENSE)。单独运行的 Deskflow 使用其自带的 GPL-2.0-only 和 OpenSSL 例外，Sparkle 许可在应用资源目录中。
