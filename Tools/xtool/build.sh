#!/usr/bin/env bash
# 用 xtool 在没有 Mac 的 Linux 上编译本工程，产出未签名 IPA。
#
# 前置条件（只需一次）：
#   1. 安装 xtool：https://xtool.sh  （AppImage 或 install.sh）
#   2. 给它一个 Apple SDK：xtool sdk install /path/to/Xcode.xip
#      —— 这一步需要 Xcode.xip / Xcode.app / darwin.xtoolsdk，取自 developer.apple.com。
#      在 Mac 上可以直接：xtool sdk install /Applications/Xcode.app
#      （xtool 会把它压成 Linux 可用的 Darwin Swift SDK，之后同一台 Linux 机器都能用）
#
# 用法：Tools/xtool/build.sh [debug|release]
set -euo pipefail

cd "$(dirname "$0")/../.."
CONFIG="${1:-release}"

# 允许用 XTOOL=/path/to/xtool 指定可执行文件（例如解包后的 AppImage）
XTOOL="${XTOOL:-xtool}"
if ! command -v "$XTOOL" >/dev/null 2>&1; then
  echo "找不到 xtool（可用 XTOOL=/path/to/xtool 指定）。安装方法见 https://xtool.sh" >&2
  exit 1
fi

echo "== xtool =="; "$XTOOL" --version
echo "== SDK =="
# 注意 "Not installed" 里也含 installed，必须匹配行首的否定
if "$XTOOL" sdk status 2>&1 | grep -qiE "^\s*not installed"; then
  cat >&2 <<'MSG'
还没有安装 Darwin SDK，xtool 无法编译 iOS。
  xtool sdk install /path/to/Xcode.xip      # 或 /Applications/Xcode.app（在 Mac 上）
MSG
  exit 2
fi
"$XTOOL" sdk status

# 生成 Xcode 工程（仓库里不提交 .xcodeproj，靠 XcodeGen 现场生成）
if command -v xcodegen >/dev/null 2>&1; then
  echo "== xcodegen =="
  xcodegen generate
elif [ ! -d SkeuoMusic.xcodeproj ]; then
  echo "缺少 SkeuoMusic.xcodeproj，且没有 xcodegen（brew install xcodegen / 下载 release 二进制）" >&2
  exit 3
fi

echo "== build ($CONFIG) =="
mkdir -p build
set +e
"$XTOOL" dev build -c "$CONFIG" --ipa --verbose 2>&1 | tee build/xtool-build.log
STATUS=${PIPESTATUS[0]}
set -e

echo "== 汇总 =="
grep -E "error:|BUILD FAILED|BUILD SUCCEEDED" build/xtool-build.log | head -40 || true
IPA=$(find . -name "*.ipa" -newermt '-10 minutes' | head -1)
if [ "$STATUS" -ne 0 ]; then
  echo "编译失败（退出码 $STATUS），完整日志 build/xtool-build.log" >&2
  exit "$STATUS"
fi
if [ -n "$IPA" ]; then
  cp "$IPA" SkeuoMusic-unsigned.ipa
  echo "IPA: $(pwd)/SkeuoMusic-unsigned.ipa"
else
  echo "编译通过，但没有找到 .ipa（可能只产出 .app）"
  find . -name "*.app" -maxdepth 6 | head -5
fi
