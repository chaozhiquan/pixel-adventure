#!/bin/bash
# 在 macOS 构建机上运行：编译 arm64 本体并组装未签名 IPA
set -euo pipefail
cd "$(dirname "$0")"

SDK_PATH=$(xcrun --sdk iphoneos --show-sdk-path)
swift build -c release --sdk "$SDK_PATH" --triple arm64-apple-ios16.0
BIN_DIR=$(swift build -c release --sdk "$SDK_PATH" --triple arm64-apple-ios16.0 --show-bin-path)
echo "bin dir: $BIN_DIR"

rm -rf Payload PixelAdventure.app PixelAdventure.ipa
mkdir -p PixelAdventure.app
cp "$BIN_DIR/PixelAdventure" PixelAdventure.app/
cp Info.plist PixelAdventure.app/
# 编译启动屏（缺了它系统会按老款小屏尺寸缩放，出现上下黑边）
if [ -f LaunchScreen.storyboard ]; then
  xcrun ibtool --errors --warnings --notices --compile PixelAdventure.app/LaunchScreen.storyboardc LaunchScreen.storyboard
fi
# SwiftPM 资源包（音乐/音效），存在时一并装入
for b in "$BIN_DIR"/*.bundle; do
  [ -e "$b" ] && cp -R "$b" PixelAdventure.app/
done
printf 'APPL????' > PixelAdventure.app/PkgInfo

mkdir -p Payload
cp -R PixelAdventure.app Payload/
zip -qry PixelAdventure.ipa Payload
ls -la PixelAdventure.ipa
echo BUILD_OK
