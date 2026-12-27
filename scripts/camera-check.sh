#!/bin/bash
# camera-check.sh — 用 AVFoundation 枚举摄像头（只枚举、不采集，不弹权限框）
#
# 为什么用 Swift 而不是 system_profiler：
#   system_profiler 只能告诉你"系统看见了设备"，AVFoundation 才能告诉你
#   "应用层能不能拿到、支持多少格式、最高分辨率多少" —— 这才是"能不能用"的判据。
#
# 用法：bash scripts/camera-check.sh
# 依赖：swiftc（xcode-select --install 提供的 Command Line Tools 自带，无需 Xcode）
#
# 判读：
#   设备数 2 + 最高分辨率 2592x1944 → 前置与后置都正常（本机 15.8.5 / 26 均如此）
#   设备数 0 → 先查 USB 端口定制（摄像头被裁掉了），再查 system_profiler

set -eu
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

command -v swiftc >/dev/null || { echo "缺少 swiftc：xcode-select --install 后再试" >&2; exit 1; }

cat > "$TMP/camlist.swift" <<'SWIFT'
import Foundation
import AVFoundation

let ds = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external],
                                          mediaType: .video, position: .unspecified)
print("设备数：\(ds.devices.count)")
for d in ds.devices {
    print("=== \(d.localizedName)")
    print("  uniqueID : \(d.uniqueID)")
    print("  modelID  : \(d.modelID)")
    print("  formats  : \(d.formats.count)")
    let best = d.formats.max { a, b in
        let sa = CMVideoFormatDescriptionGetDimensions(a.formatDescription)
        let sb = CMVideoFormatDescriptionGetDimensions(b.formatDescription)
        return Int(sa.width) * Int(sa.height) < Int(sb.width) * Int(sb.height)
    }
    if let b = best {
        let dim = CMVideoFormatDescriptionGetDimensions(b.formatDescription)
        print("  最高分辨率: \(dim.width)x\(dim.height)")
    }
}
SWIFT

swiftc -O "$TMP/camlist.swift" -o "$TMP/camlist" 2>/dev/null
"$TMP/camlist"

echo
echo "-- 驱动栈 --"
kmutil showloaded --list-only 2>/dev/null | grep -i "UVCService" \
  | sed 's/^ *//' || echo "  没有 com.apple.UVCService（异常）"

echo
echo "-- 提示 --"
echo "· 本脚本只枚举，不采集；要实际出画面请用 照片/Photo Booth/FaceTime（首次会弹摄像头权限）"
echo "· 设备数 0 时先查 USBToolBox/UTBDefault 的端口 map，不要加第三方摄像头 kext"
