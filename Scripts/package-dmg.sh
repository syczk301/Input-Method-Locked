#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "${1:-}" != "--skip-build" ]]; then
  bash build.sh
fi
APP="build/输入与滚动.app"
codesign --verify --strict "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
DMG="build/Input-and-Scroll-$VERSION-universal.dmg"
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/input-method-locked-dmg.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$(basename "$APP")"
ln -s /Applications "$STAGE/Applications"
cat > "$STAGE/Read Me.txt" <<'TEXT'
输入与滚动 · Input & Scroll

将「输入与滚动」拖入应用程序，从菜单栏配置输入法、鼠标与触控板。
跨设备控制默认关闭。Windows 端使用 Deskflow 1.27.0，客户端名称设为 Windows。
首次配对请核对两端证书指纹。Control + Option + Esc 返回 Mac。
macOS 13+。Apple 芯片 Mac 使用键鼠共享需要 macOS 14+。
本版为临时签名，未经 Apple 公证。更新后可能需重新授权辅助功能。

Drag the app to Applications. On Apple silicon, sharing requires macOS 14+.
Deskflow 1.27.0 is bundled as a separate executable. License and source:
https://github.com/deskflow/deskflow/tree/v1.27.0
https://github.com/syczk301/Input-Method-Locked/releases/tag/v0.7.1
TEXT
hdiutil create -volname "输入与滚动" -srcfolder "$STAGE" -format UDZO \
  -imagekey zlib-level=9 -fs HFS+ -ov "$DMG"
hdiutil verify "$DMG"
/usr/bin/python3 Scripts/verify-dmg.py "$DMG" "$APP"
(cd build && shasum -a 256 "$(basename "$DMG")" > SHA256SUMS.txt)
echo "Packaged: $PWD/$DMG"
