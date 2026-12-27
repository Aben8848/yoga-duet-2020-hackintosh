#!/bin/bash
# check-hid-patch.sh — 检查 IOHIDFamily「拔键盘 panic」补丁的定位是否正确，并回看补丁后有没有再崩
#
# 重要概念（详见 docs/17）：
#   OpenCore 的 Kernel→Patch 是**在内存里**改内核文本，**不会**写回磁盘上的内核缓存。
#   所以：磁盘上的 BootKernelExtensions.kc 里**永远**能找到原始 Find 串 —— 这不代表补丁没生效！
#
# 本脚本做两件事：
#   1) 定位校验：Find 串在磁盘 kc 里是否唯一命中、命中处的 +0x1e 是不是 48 8b 78 48
#      （= 补丁确实指着 panic 里那条访存指令）
#   2) 结果校验：列出最近的 Kernel panic，看补丁之后是否还出现 IOHIDDevice::didTerminate
#
# 用法：bash scripts/check-hid-patch.sh [内核缓存路径]

set -u
KC="${1:-/System/Library/KernelCollections/BootKernelExtensions.kc}"
[ -f "$KC" ] || { echo "找不到内核缓存：$KC" >&2; exit 1; }

echo "内核缓存：$KC  ($(stat -f%z "$KC") 字节)"
echo "系统：$(sw_vers -productVersion) / $(uname -r)"
echo

python3 - "$KC" <<'PY'
import sys
FIND=bytes.fromhex("554889e5415741564154534889cb4189d64989f74989fc488b87c8000000488b7848e8414e0200498b8424c8000000f64068017411b1018888b00000004489b0b4000000880b488b7848e8234e0200")
kc=open(sys.argv[1],'rb').read()
n=kc.count(FIND)
print(f"Find 串命中次数：{n}")
if n==0:
    print("  ✗ 磁盘 kc 里找不到这条函数体：内核版本与补丁不匹配，补丁不会生效（panic 会回来）")
elif n==1:
    off=kc.find(FIND)
    tail=kc[off+0x1e:off+0x1e+4]
    print(f"  ✓ 唯一命中 fileoff=0x{off:x}")
    print(f"    +0x1e 的 4 字节：{tail.hex(' ')}  （期望 48 8b 78 48 = mov rdi,[rax+0x48]）")
    print("    注意：磁盘上保留原版字节是正常的（OC 只在内存打补丁），不能据此判定补丁失效")
else:
    print(f"  ⚠ 命中 {n} 处，说明这段机器码在内核里不唯一，补丁可能误伤别处，建议加长 Find 串")
PY

echo
echo "── 最近的 Kernel panic（Top 5）"
ls -t /Library/Logs/DiagnosticReports/Kernel-*.panic 2>/dev/null | head -5 | while read -r p; do
  ts="$(basename "$p" .panic | sed 's/^Kernel-//')"
  hit=$(grep -c "IOHIDDevice12didTerminate" "$p" 2>/dev/null || true)
  [ -z "$hit" ] && hit=0
  if [ "$hit" -gt 0 ]; then
    echo "  $ts  ← IOHIDDevice::didTerminate（拔键盘那类）"
  else
    echo "  $ts  （非 IOHID 类）"
  fi
done
[ -z "$(ls -t /Library/Logs/DiagnosticReports/Kernel-*.panic 2>/dev/null)" ] && echo "  没有 panic 报告"

echo
echo "── 结论怎么读"
cat <<'EOF'
  · Find 唯一命中 + +0x1e 字节对 = 补丁「指对了地方」；
  · 真正的生效判定只有一个：**拔几次磁吸键盘，不重启就说明生效**；
  · 补丁后仍出现新的 IOHID didTerminate panic = 没生效（检查 OC 是否真的用这份 config 启动）。
EOF
