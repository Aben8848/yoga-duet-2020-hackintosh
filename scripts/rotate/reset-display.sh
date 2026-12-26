#!/bin/bash
# 屏幕看不清/黑屏时的"盲操作"救回脚本：强制回到横屏 960x600 HiDPI
# 用法: ⌘+空格 → 输入 reset-display → 回车；或桌面双击运行
DP="$HOME/Library/Scripts/rotate/displayplacer"
[ -x "$DP" ] || DP="$(cd "$(dirname "$0")" && pwd)/displayplacer"
ID="$("$DP" list | awk -F': ' '/Persistent screen id/{print $2; exit}')"
"$DP" "id:$ID degree:0 res:960x600 color_depth:8 scaling:on"
echo "已重置: degree:0 res:960x600 scaling:on (id:$ID)"
