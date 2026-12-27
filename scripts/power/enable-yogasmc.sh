#!/bin/bash
# enable-yogasmc.sh — 打开 EFI 里的 YogaSMC.kext（用于"看见"风扇转速与温度）
#
# 前提：EFI 分区可写（内建 ESP 已挂载，或从 U 盘 EFI 直接改）
# 用法：sudo bash scripts/power/enable-yogasmc.sh [/Volumes/EFI]
#
# 做了什么：把 config.plist 里 Kernel→Add 中 BundlePath 含 YogaSMC 的那一项 Enabled 改为 true
#           （自动备份 config.plist.yogasmc-bak-<时间>，改完 plutil -lint 校验）
# 回退：把备份覆盖回去，或再跑一次本脚本加 --off

set -eu
MNT="${1:-/Volumes/EFI}"
[ -d "$MNT/EFI/OC" ] || { echo "找不到 $MNT/EFI/OC（先挂载 EFI 分区：sudo diskutil mount disk0s1）" >&2; exit 1; }
CFG="$MNT/EFI/OC/config.plist"
[ -f "$CFG" ] || { echo "找不到 config.plist" >&2; exit 1; }

ON=1
for a in "$@"; do [ "$a" = "--off" ] && ON=0; done

TS="$(date '+%Y%m%d-%H%M%S')"
cp "$CFG" "$CFG.yogasmc-bak-$TS"
echo "已备份：$CFG.yogasmc-bak-$TS"

python3 - "$CFG" "$ON" <<'PY'
import plistlib,sys
p,on=sys.argv[1],sys.argv[2]=="1"
d=plistlib.load(open(p,'rb'))
add=d.get('Kernel',{}).get('Add',[])
hit=0
for k in add:
    bp=k.get('BundlePath','')
    if 'YogaSMC' in bp:
        hit+=1
        old=k.get('Enabled')
        k['Enabled']=on
        print(f"  {bp}: Enabled {old} -> {on}")
if not hit:
    print("  ✗ Kernel→Add 里没有 YogaSMC.kext，请先把 kext 放进去再跑"); sys.exit(2)
plistlib.dump(d,open(p,'wb'))
PY

plutil -lint "$CFG"
echo
echo "改完了。重启后在 YogaSMC 客户端/菜单里看风扇转速与温度。"
echo "若进不去系统或 Fn 键失灵：用备份覆盖回去（$CFG.yogasmc-bak-$TS）"
echo "注意：消费级 IdeaPad 上“能读传感器”概率高，“能手动改转速”取决于 EC 是否开放方法，可能只能看不能改。"
