#!/bin/bash
# 安装内屏 HiDPI override（YOGA Duet 2020, EDID 0e6f:1301）
# 用法: sudo bash install-hidpi-override.sh
set -e
DIR="/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-e6f"
SRC="$(cd "$(dirname "$0")" && pwd)/DisplayProductID-1301.plist"
[ -f "$SRC" ] || { echo "找不到 $SRC"; exit 1; }
mkdir -p "$DIR"
cp "$SRC" "$DIR/DisplayProductID-1301.plist"
chown root:wheel "$DIR" "$DIR/DisplayProductID-1301.plist"
chmod 755 "$DIR"
chmod 644 "$DIR/DisplayProductID-1301.plist"
echo "已安装: $DIR/DisplayProductID-1301.plist"
echo "下一步: ~/Library/Scripts/rotate/mode.sh 1   # 切 960x600 HiDPI"
