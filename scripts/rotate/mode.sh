#!/bin/bash
# 内屏模式快捷切换（横向）
DP=~/Library/Scripts/rotate/displayplacer
ID=975590A5-804B-A164-6FBC-1932A5B09B18
case "$1" in
  1) $DP "id:$ID res:960x600  color_depth:8 scaling:on"  ;;   # HiDPI 960x600  (1920x1200 背板, 16:10)
  2) $DP "id:$ID res:1080x607 color_depth:8 scaling:on"  ;;   # HiDPI 1080x607 (2160x1214 背板)
  3) $DP "id:$ID res:2160x1350 color_depth:8 scaling:off" ;;   # 原生 2160x1350
  4) $DP "id:$ID res:1600x1000 color_depth:8 scaling:off" ;;   # 1600x1000
  *) echo "用法: mode.sh 1|2|3|4"; exit 1 ;;
esac
sleep 1; ~/Library/Scripts/rotate/displayplacer list | grep -E "^Resolution|^Scaling"
