#!/bin/bash
# 把旋转/分辨率工具装到 ~/Library/Scripts/rotate/
# 用法: bash install-rotate-tools.sh（不需要 sudo）
set -e
DEST="$HOME/Library/Scripts/rotate"
SRC="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$DEST"
# displayplacer 取自仓库 tools/ 目录
if [ -f "$SRC/../../tools/displayplacer" ]; then
  cp "$SRC/../../tools/displayplacer" "$DEST/displayplacer"
fi
cp "$SRC/mode.sh" "$SRC/reset-display.sh" "$DEST/" 2>/dev/null || true
chmod +x "$DEST"/* 2>/dev/null || true
xattr -d com.apple.quarantine "$DEST/displayplacer" 2>/dev/null || true
echo "已安装到 $DEST"
"$DEST/displayplacer" list | head -8
