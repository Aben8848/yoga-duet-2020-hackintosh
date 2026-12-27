#!/bin/bash
# alc287-amp.sh — 激活 ALC287 内置扬声器功放（Yoga Duet 2020 / 82E9）
#
# 背景：ALC287 的功放挂在 vendor 节点 0x20 的 COEF 寄存器上，默认关闭，
#       且每次音频流重建都会被复位。故需常驻重写。
#
# 2026-12 更新（省电）：不再"每 2 秒无条件写 15 条"，改成按需：
#   · 没有音频输出 → 直接退出（约 0.02s）
#   · 正在输出     → 才写 COEF（约 0.13s）
#   判定：coreaudiod 在有输出时持有 pmset 断言 context.preventuseridlesleep。
#   原版实测 0.128s/次 ≈ 常占 5% 一个核，且每 2 秒把 CPU 从空闲唤醒。
#
# 用法：
#   ./alc287-amp.sh                          # 按需：空闲即退出
#   ./alc287-amp.sh --force                  # 无条件写一次（登录时用）
#   GAIN_L=0x47 GAIN_R=0x4c ./alc287-amp.sh  # 自定义增益（默认 0x41 / 0x46）
#
# 依赖：同目录下 alc-verb，且 boot-args 含 alcverbs=1

set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
ALC="$DIR/alc-verb"
[ -x "$ALC" ] || ALC="$(command -v alc-verb 2>/dev/null)"
[ -x "$ALC" ] || { echo "找不到 alc-verb" >&2; exit 1; }

FORCE=0
for a in "$@"; do [ "$a" = "--force" ] && FORCE=1; done
[ "${ALC287_AMP_FORCE:-0}" = "1" ] && FORCE=1

if [ "$FORCE" -ne 1 ]; then
  pmset -g assertions 2>/dev/null | grep -q "context.preventuseridlesleep" || exit 0
fi

NID=0x20          # vendor / amplifier node
COEF_IDX=0x500    # SET_COEF_INDEX
COEF_DAT=0x4b0    # SET_PROC_COEF
GAIN_L="${GAIN_L:-0x41}"
GAIN_R="${GAIN_R:-0x46}"

w() { "$ALC" "$NID" "$1" "$2" >/dev/null 2>&1; }

# --- 左声道 ---
w $COEF_IDX 0x24
w $COEF_DAT "$GAIN_L"
w $COEF_IDX 0x26
w $COEF_DAT 0x02
w $COEF_DAT 0x00
w $COEF_DAT 0x00
w $COEF_DAT 0x20

# --- 右声道 ---
w $COEF_IDX 0x24
w $COEF_DAT "$GAIN_R"
w $COEF_IDX 0x26
w $COEF_DAT 0x0c
w $COEF_DAT 0x00
w $COEF_DAT 0x2a
w $COEF_DAT 0x20

exit 0
