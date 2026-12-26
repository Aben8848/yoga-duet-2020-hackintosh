#!/bin/bash
# battery-watch.sh — 判定"插着电源却在掉电"
#
# 用法：
#   bash battery-watch.sh [采样秒数，默认 180]
#
# 原理：不看 UI 的"充电中"，只看**电池实际剩余容量（mAh）**的变化方向。
#   - 容量上升 → 真的在充电
#   - 容量下降 → 实际在放电（哪怕系统显示 AC 已连接 / 正在充电）
#
# 注意：本机 ACPI 报告的 `Amperage` 符号与 Apple 约定相反（放电时也为正），
# 所以本脚本不采信 Amperage 的正负，只采信 mAh 的走势。

set -u
DUR=${1:-180}
STEP=15
TMP=$(mktemp)

read_batt() {
  ioreg -rc AppleSmartBattery -w0
}

field() { # field <key> <text>
  printf '%s' "$2" | grep -o "\"$1\" = [^;]*" | head -1 | sed 's/.*= //' | tr -d '"{} '
}

echo "采样 ${DUR}s（每 ${STEP}s 一次），期间请保持电源连接状态不变..."
echo "时间      容量mAh   电压mV   系统认为   AC     状态"
first=""
last=""
i=0
end=$(( $(date +%s) + DUR ))
while [ "$(date +%s)" -lt "$end" ]; do
  S=$(read_batt)
  cap=$(field CurrentCapacity "$S")
  mv=$(field Voltage "$S")
  chg=$(field IsCharging "$S")
  ext=$(field ExternalConnected "$S")
  amp=$(field Amperage "$S")
  [ -z "$first" ] && first=$cap
  last=$cap
  printf "%s  %6s  %7s  %8s  %5s  (%s mA)\n" "$(date +%H:%M:%S)" "$cap" "$mv" "$chg" "$ext" "$amp"
  sleep $STEP
done

if [ -n "$first" ] && [ -n "$last" ]; then
  d=$(( last - first ))
  echo
  echo "== 结论 =="
  echo "起始 ${first} mAh → 结束 ${last} mAh，净变化 ${d} mAh"
  if [ "$d" -gt 5 ]; then
    echo "→ 正在充电（正常）"
  elif [ "$d" -lt -5 ]; then
    echo "→ 实际在放电：电源没有真正供电（换口/换线/去掉扩展坞后重测）"
  else
    echo "→ 基本持平：可能处于充电暂停（电池接近满、或适配器功率刚好持平）"
  fi
fi
rm -f "$TMP"