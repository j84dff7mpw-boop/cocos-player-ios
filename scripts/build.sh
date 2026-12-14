#!/usr/bin/env bash
# CocosPlayer 一键构建脚本（仅支持 macOS）
#
# 用法:
#   bash scripts/build.sh                          # 产出未签名 IPA（配合 Sideloadly/AltStore 使用）
#   DEVELOPMENT_TEAM=XXXXXXXXXX bash scripts/build.sh  # 使用开发者账号自动签名（需 Xcode 已登录账号）
set -euo pipefail
cd "$(dirname "$0")/.."

# 1. 确保 XcodeGen 可用
if ! command -v xcodegen >/dev/null 2>&1; then
    echo "[1/4] 未检测到 XcodeGen，使用 Homebrew 安装..."
    brew install xcodegen
else
    echo "[1/4] XcodeGen 已就绪"
fi

# 2. 生成 Xcode 工程
echo "[2/4] 生成 Xcode 工程..."
xcodegen generate

# 3. 编译
echo "[3/4] 编译 iphoneos ..."
BUILD_ARGS=(
    -project CocosPlayer.xcodeproj
    -scheme CocosPlayer
    -configuration Release
    -sdk iphoneos
    -destination "generic/platform=iOS"
    -derivedDataPath build
)
if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
    echo "    使用 DEVELOPMENT_TEAM=${DEVELOPMENT_TEAM} 自动签名"
    xcodebuild "${BUILD_ARGS[@]}" \
        DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM}" \
        CODE_SIGN_STYLE=Automatic \
        -allowProvisioningUpdates \
        build
    OUTPUT_NAME="CocosPlayer-signed.ipa"
else
    echo "    未提供 DEVELOPMENT_TEAM，产出未签名 IPA"
    xcodebuild "${BUILD_ARGS[@]}" CODE_SIGNING_ALLOWED=NO ENABLE_DEBUG_DYLIB=NO build
    OUTPUT_NAME="CocosPlayer-unsigned.ipa"
fi

# 4. 打包
echo "[4/4] 打包 IPA ..."
APP_PATH=$(find build/Build/Products -maxdepth 2 -name "*.app" -type d | head -n 1)
if [[ -z "${APP_PATH}" ]]; then
    echo "错误：未找到 .app 产物"
    exit 1
fi
rm -rf dist/Payload
mkdir -p dist/Payload
cp -R "${APP_PATH}" dist/Payload/
OUTPUT_ABS="$(pwd)/dist/${OUTPUT_NAME}"
rm -f "${OUTPUT_ABS}"
(cd dist && ditto -c -k --keepParent Payload "${OUTPUT_ABS}")
echo "完成：${OUTPUT_ABS}"
