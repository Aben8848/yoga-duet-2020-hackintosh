#!/bin/bash
# battery-saving.sh — 电池模式省电设置（需要一次 root 密码，自带还原脚本）
#
# ⚠️ 这会改系统行为（睡眠策略 / 唤醒源 / 低电量模式默认值）。
#    属于可选优化：作者评估后**没有在本机执行**，要不要跑由你决定。
#
# 用法：sudo bash scripts/power/battery-saving.sh
# 还原：脚本会在同目录生成 battery-restore.sh（记录的是你**本机改之前**的真实取值）

set -eu
[ "$(id -u)" = "0" ] || { echo "请用 sudo 运行：sudo bash $0" >&2; exit 1; }

DIR="$(cd "$(dirname "$0")" && pwd)"
RESTORE="$DIR/battery-restore.sh"
KEYS="tcpkeepalive proximitywake ttyskeepawake standbydelaylow lowpowermode"

# 读「电池模式」当前值
cur() {
  pmset -g custom 2>/dev/null \
    | awk '/^Battery Power/{f=1;next} /^AC Power/{f=0} f' \
    | awk -v k="$1" '$1==k{print $2; found=1} END{if(!found) print ""}'
}

echo "== 记录当前（电池模式）取值"
{
  echo "#!/bin/bash"
  echo "# 自动生成的还原脚本（生成于 $(date '+%F %T')，系统 $(sw_vers -productVersion)）"
  echo "set -e"
  for k in $KEYS; do
    old="$(cur "$k")"
    [ -n "$old" ] || continue
    echo "pmset -b $k $old    # 原值 $old"
  done
  echo "echo 已按改前记录还原；用 pmset -g custom 复核"
} > "$RESTORE"
chmod +x "$RESTORE"
sed 's/^/   /' "$RESTORE"

echo "== 应用省电设置（仅电池模式 -b，接电时不变）"
pmset -b tcpkeepalive 0        # 关 Maintenance Sleep 里的 TCPKeepAlive 定时唤醒
pmset -b proximitywake 0       # 关"附近设备唤醒"
pmset -b ttyskeepawake 0       # 终端会话不再阻止睡眠
pmset -b standbydelaylow 3600  # 低电量下 1 小时进 standby（原 3 小时）
pmset -b lowpowermode 1        # 电池下默认开低电量模式

echo
echo "== 现在的电池策略"
pmset -g custom | awk '/^Battery Power/{f=1} /^AC Power/{f=0} f'

cat <<EOF

== 说明（哪些刻意没动）
  hibernatemode  已是 0（不写内存镜像），保持
  powernap / womp 已是 0，保持
  displaysleep / sleep 依个人习惯，没改；本机合盖睡觉醒曾 panic，属 PM991a 链路问题（docs/06），与省电设置无关

还原：sudo bash $RESTORE
EOF
