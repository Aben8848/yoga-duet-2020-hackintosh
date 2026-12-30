#!/bin/bash
# 安装"睡眠记录" LaunchAgent：每 60 秒把 pmset 日志里的睡眠/唤醒/失败事件
# 追加到 ~/Library/Logs/sleeplog/睡眠记录.txt
# 用法：bash install-sleeplog.sh
set -e

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="$HOME/Library/Scripts/sleeplog"
PLIST="$HOME/Library/LaunchAgents/com.ben.sleeplog.plist"
PY="$(command -v python3 || echo /usr/bin/python3)"

mkdir -p "$DEST" "$HOME/Library/Logs/sleeplog" "$HOME/Library/LaunchAgents"
cp "$SRC/sleeplog.py" "$DEST/sleeplog.py"
chmod +x "$DEST/sleeplog.py"

cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>com.ben.sleeplog</string>
    <key>ProgramArguments</key>
    <array>
        <string>$PY</string>
        <string>$DEST/sleeplog.py</string>
    </array>
    <key>RunAtLoad</key><true/>
    <key>StartInterval</key><integer>60</integer>
    <key>StandardErrorPath</key><string>/tmp/sleeplog.err</string>
    <key>StandardOutPath</key><string>/tmp/sleeplog.out</string>
    <key>ProcessType</key><string>Background</string>
</dict>
</plist>
PLISTEOF

plutil -lint "$PLIST"
launchctl bootout "gui/$(id -u)/com.ben.sleeplog" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

# 首次回填历史
"$PY" "$DEST/sleeplog.py" || true
echo "已安装。记录文件：$HOME/Library/Logs/sleeplog/睡眠记录.txt"
echo "核对：tail -6 \"$HOME/Library/Logs/sleeplog/睡眠记录.txt\""
