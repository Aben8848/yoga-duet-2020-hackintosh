#!/bin/bash
# install-alc287-amp.sh — 把 ALC287 功放补丁安装为开机自启的 LaunchAgent
#
# 安装位置：
#   ~/Library/Scripts/alc287amp/{alc-verb,amp.sh}
#   ~/Library/LaunchAgents/local.alc287amp.plist
#
# 特性：
#   RunAtLoad            → 登录时用 --force 无条件写一次（保证开机就有外放）
#   StartInterval=2      → 每 2 秒触发一次，但脚本内部判空：没在播放就立刻退出
#                          （见 alc287-amp.sh 头部说明；老版本是无条件写，白烧 CPU）
#
# 卸载：launchctl bootout gui/$(id -u)/local.alc287amp && rm -f ~/Library/LaunchAgents/local.alc287amp.plist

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
  <array>
    <string>$DST/amp.sh</string>
    <string>--force</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>StartInterval</key><integer>2</integer>
  <key>StandardErrorPath</key><string>/tmp/alc287amp.err</string>
</dict>
</plist>
EOF

# 兼容旧安装：若有别的 alc287 标签在跑（早期版本可能用了带用户名的标签），先卸载
OLD=$(launchctl list 2>/dev/null | awk '/alc287/ && $3 != "'"$LABEL"'" {print $3}')
for l in $OLD; do
  echo "发现旧标签 $l，卸载"
  launchctl bootout "gui/$(id -u)/$l" 2>/dev/null || launchctl unload "$HOME/Library/LaunchAgents/$l.plist" 2>/dev/null || true
done

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null || launchctl load "$PLIST"

echo "已安装：$DST"
echo "已加载：${LABEL}（RunAtLoad --force + 每 2 秒按需）"
echo "验证：launchctl list | grep alc287  → 退出码应为 0"
echo "播放一段声音测试；若仍无声，检查 boot-args 是否含 alcverbs=1（26 上还要求 SimpleHDA 已加载）"
