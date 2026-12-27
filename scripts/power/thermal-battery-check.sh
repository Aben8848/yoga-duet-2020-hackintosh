#!/bin/bash
# thermal-battery-check.sh — 散热 / 风扇 / 电池 只读体检（不需要密码）
#
# 用法：bash scripts/power/thermal-battery-check.sh
# 输出四件事：电池真实状态、风扇/温度在 macOS 侧可见性、谁在阻止睡眠/唤醒、常驻 USB 设备

echo "=============================================================="
echo " YOGA Duet 2020 (82E9) · 散热与电池体检    $(date '+%Y-%m-%d %H:%M')"
echo "=============================================================="

echo
echo "── 1. 机器与系统"
sysctl -n machdep.cpu.brand_string
echo "机型(伪装): $(sysctl -n hw.model)    系统: $(sw_vers -productVersion) ($(uname -r))"

echo
echo "── 2. 电池（EC 实测）"
ioreg -rn AppleSmartBattery 2>/dev/null | tr ',' '\n' \
  | grep -E '"(CycleCount|DesignCapacity|MaxCapacity|CurrentCapacity|Temperature|ExternalConnected|IsCharging|Voltage|PermanentFailureStatus)"' \
  | sed 's/^ *//'
python3 - <<'PY'
import subprocess,re
t=subprocess.run(['ioreg','-rn','AppleSmartBattery'],capture_output=True,text=True).stdout
def g(k):
    m=re.search(r'"%s" = (-?\d+)'%k,t)
    return int(m.group(1)) if m else None
d,mx,cur,cc=g('DesignCapacity'),g('MaxCapacity'),g('CurrentCapacity'),g('CycleCount')
if d and mx:
    print(f"   → 健康度: {mx/d*100:.1f}%   循环次数: {cc}")
    print(f"   → 设计电量约 {d*8.4/1000:.1f} Wh，当前满容量约 {mx*8.4/1000:.1f} Wh")
PY
pmset -g batt | tail -1

echo
echo "── 3. 风扇 / 温度传感器（SMC 键探测）"
F=$(ioreg -l -w0 2>/dev/null | grep -oE '"(F[0-9]Ac|F[0-9]Tg|FNum|TC0P|TC0D|Tp0P|TA0P)"' | sort -u | tr '\n' ' ')
if [ -z "$F" ]; then
  echo "   ✗ 系统里没有任何风扇/温度 SMC 键（F0Ac / F0Tg / TC0P …）"
  echo "     → 风扇完全由 EC 固件自动管理，macOS 侧看不见也改不了"
  echo "     → Macs Fan Control / iStat 这类靠 SMC 的工具装了也读不到"
else
  echo "   可用键: $F"
fi
echo "   EC 设备: $(ioreg -c AppleACPIEC -r 2>/dev/null | grep -c AppleACPIEC) 个（YogaSMC 的前提）"
echo "   联想 VPC 设备: $(ioreg -p IOACPIPlane -w0 -l 2>/dev/null | grep -c '<"VPC2004">') 个   IdeaPad 设备: $(ioreg -p IOACPIPlane -w0 -l 2>/dev/null | grep -c '<"IDEA2004">') 个"

echo
echo "── 4. 热压力 / 是否被降频"
pmset -g therm 2>&1 | head -8

echo
echo "── 5. 电源策略（当前）"
pmset -g custom | sed 's/^/   /'

echo
echo "── 6. 谁在阻止睡眠 / 谁在唤醒"
pmset -g assertions 2>/dev/null | head -12 | sed 's/^/   /'
echo "   最近的睡眠/唤醒事件："
pmset -g log 2>/dev/null | grep -E "Wake from|Sleep  " | tail -6 | sed 's/^/   /'

echo
echo "── 7. 功放守护任务（老版本会每 2 秒唤醒 CPU）"
launchctl list 2>/dev/null | grep alc287 | sed 's/^/   /'
if [ -x "$HOME/Library/Scripts/alc287amp/amp.sh" ]; then
  echo -n "   空闲一次耗时: "
  { /usr/bin/time -p "$HOME/Library/Scripts/alc287amp/amp.sh" >/dev/null 2>/tmp/_alc287_t; } 2>/dev/null
  grep real /tmp/_alc287_t | awk '{print $2" 秒"}'; rm -f /tmp/_alc287_t
  echo "   （按需版：音频不播放时不干活；播放时才写 COEF）"
fi

echo
echo "── 8. 常驻 USB 设备（每个都会持续吃电）"
ioreg -p IOUSB -w0 -l 2>/dev/null | grep "USB Product Name" | sed 's/.*= //' | sort -u | sed 's/^/   /'

echo
echo "── 9. 结论速览"
echo "   · 风扇：EC 自管，系统不可见；要“看见并控制”只能上 YogaSMC（VPC2004/IDEA2004 都在才可行）"
echo "   · 电池：健康度见第 2 节；耗电大头是常驻 USB 设备、TCPKeepAlive 定时唤醒、功放守护任务"
echo "   · 省电设置：scripts/power/battery-saving.sh（需一次密码，自带还原脚本）"
echo "=============================================================="
