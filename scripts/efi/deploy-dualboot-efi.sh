#!/bin/bash
# deploy-dualboot-efi.sh — 把"合并配置（15.8.5 + 26 两套系统一张 EFI）"写入内建盘的 ESP
#
# ⚠️ 这一步会覆盖内建 ESP 上现有的 EFI/。脚本会先把现有 EFI 完整备份到 BACKUP 目录，
#    任何校验失败自动回滚。仍然建议先用 U 盘 EFI 引导一次，确认能进系统再跑本脚本。
#
# 用法：
#   sudo bash scripts/efi/deploy-dualboot-efi.sh <源EFI目录> [备份目录]
# 例：
#   sudo bash scripts/efi/deploy-dualboot-efi.sh /Volumes/1401/EFI_内建ESP_双系统 ~/Desktop/EFI备份
#
# 前提：
#   1) 源目录里是完整的 EFI/（含 BOOT/BOOTx64.efi 与 OC/config.plist），config.plist 已 plutil 通过；
#   2) 内建 ESP 通常是 disk0s1（用 `diskutil list` 确认，本机 209.7MB 那个）；
#   3) 需要 root（挂载 ESP）。

set -eu
[ "$(id -u)" = "0" ] || { echo "请用 sudo 运行" >&2; exit 1; }

SRC="${1:-}"
[ -n "$SRC" ] || { echo "用法: sudo bash $0 <源EFI目录> [备份目录]" >&2; exit 1; }
[ -d "$SRC/EFI/OC" ] && [ -f "$SRC/EFI/OC/config.plist" ] || { echo "源目录不像 EFI（缺 EFI/OC/config.plist）：$SRC" >&2; exit 1; }

# 备份到真实用户的家目录（sudo 下 $HOME 可能变成 /var/root）
REAL_HOME="$(stat -f '%Su' /dev/console 2>/dev/null | sed 's|^|/Users/|')"
[ -d "$REAL_HOME" ] || REAL_HOME="$HOME"
BACKUP="${2:-$REAL_HOME/Desktop/EFI备份-$(date '+%Y%m%d-%H%M%S')}"

echo "== 1. 找内建 ESP"
ESP="$(diskutil list | awk '/EFI EFI/ && $0 !~ /disk2/ {print $NF; exit}')"
[ -n "$ESP" ] || { echo "没找到 EFI 分区，请手动指定并用 diskutil list 核对" >&2; exit 1; }
echo "   目标分区：$ESP"

echo "== 2. 挂载"
diskutil mount "$ESP" >/dev/null || true
MNT="$(diskutil info "$ESP" | awk -F': *' '/Mount Point/{print $2}')"
[ -d "$MNT/EFI" ] || MNT="/Volumes/EFI"
[ -d "$MNT/EFI" ] || { echo "挂载失败，ESP 上还没有 EFI 目录？请先确认 $MNT" >&2; exit 1; }
echo "   挂载点：$MNT"

echo "== 3. 备份现有 EFI 到 $BACKUP"
mkdir -p "$BACKUP"
ditto "$MNT/EFI" "$BACKUP/EFI"
tar -C "$MNT" -czf "$BACKUP/EFI.tar.gz" EFI
echo "   备份完成：$(du -sh "$BACKUP" | awk '{print $1}')"

echo "== 4. 写入新 EFI"
if ! ditto "$SRC/EFI" "$MNT/EFI"; then
  echo "!! 写入失败，回滚"
  rm -rf "$MNT/EFI"; ditto "$BACKUP/EFI" "$MNT/EFI"; exit 1
fi

echo "== 5. 校验"
if ! plutil -lint "$MNT/EFI/OC/config.plist"; then
  echo "!! config.plist 校验失败，回滚"
  rm -rf "$MNT/EFI"; ditto "$BACKUP/EFI" "$MNT/EFI"; exit 1
fi
[ -f "$MNT/EFI/BOOT/BOOTx64.efi" ] || { echo "!! 缺 BOOTx64.efi，回滚"; rm -rf "$MNT/EFI"; ditto "$BACKUP/EFI" "$MNT/EFI"; exit 1; }

echo "== 6. 设为默认启动（OpenCore 在 ESP 上会被固件优先选中）"
bless --mount "$MNT" --setBoot 2>/dev/null || echo "   bless 跳过（不影响，固件启动项已在）"

echo "== 7. 卸载"
diskutil unmount "$MNT" >/dev/null || true

cat <<EOF

完成。要点：
  · 备份在：$BACKUP（建议再拷一份到 U 盘）
  · 默认系统用 bless 指定：
      sudo bless --mount /Volumes/Tahoe --setBoot    # 默认进 26
      sudo bless --mount /Volumes/mac  --setBoot     # 默认进 15.8.5
  · 选单 5 秒超时 + USB 鼠标可选（触摸屏在 UEFI 阶段不可用，见 docs/16）
  · 若开机不进系统：插 U 盘用旧 EFI 引导 → 重新挂 ESP → ditto 备份回 $MNT/EFI
EOF
