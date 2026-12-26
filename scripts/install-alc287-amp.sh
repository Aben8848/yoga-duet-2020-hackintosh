#!/bin/bash
# install-alc287-amp.sh — 把 ALC287 功放补丁安装为开机自启的 LaunchAgent
#
# 安装位置：
#   ~/Library/Scripts/alc287amp/{alc-verb,amp.sh}
#   ~/Library/LaunchAgents/local.alc287amp.plist
#
# 特性：RunAtLoad（登录即写）+ StartInterval=2（每 2 秒重写，对抗音频流重建复位）

set -eu
SRC="$(cd "$(dirname "$0")" && pwd)"
DST="$HOME/Library/Scripts/alc287amp"
PLIST="$HOME/Library/LaunchAgents/local.alc287amp.plist"
LABEL="local.alc287amp"

[ -f "$SRC/../tools/alc-verb" ] || { echo "缺少 tools/alc-verb（请从仓库根目录运行）" >&2; exit 1; }

mkdir -p "$DST" "$HOME/Library/LaunchAgents"
cp "$SRC/../tools/alc-verb" "$DST/alc-verb"
cp "$SRC/alc287-amp.sh"     "$DST/amp.sh"
chmod +x "$DST/alc-verb" "$DST/amp.sh"
xattr -d com.apple.quarantine "$DST/alc-verb" 2>/dev/null || true

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$DST/amp.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>StartInterval</key><integer>2</integer>
  <key>StandardErrorPath</key><string>/tmp/alc287amp.err</string>
</dict>
</plist>
EOF

launchctl unload "$PLIST" 2>/dev/null || true
launchctl load  "$PLIST"
"$DST/amp.sh"

echo "已安装：$DST"
echo "已加载：${LABEL}（RunAtLoad + 每 2 秒重写）"
echo "播放一段声音测试；若无声，检查 boot-args 是否含 alcverbs=1"