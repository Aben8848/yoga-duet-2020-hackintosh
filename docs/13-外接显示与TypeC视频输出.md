# 13 · 外接显示与 Type-C 视频输出

> 结论先说：**本机 macOS 下 Type-C 可以正常输出视频信号**（左侧两个全功能口）。
> 这不是"理论上应该行"，已由两部分证据支撑：硬件规格 + 本机核显 framebuffer 实测。

---

## 1. 硬件事实：哪些口能出画面

YOGA Duet 2020（82E9）机身只有 USB-C，没有 HDMI。三个口能力不同，**能不能出画面只看左侧两个**：

| 位置 | 接口 | 能力 | 能否输出视频 |
|---|---|---|---|
| 左侧（上） | USB-C 全功能 | PD 充电 + **DP Alt Mode 视频输出（规格 4K@60Hz）** + USB 3.2 Gen1 | ✅ 是 |
| 左侧（下） | USB-C 全功能 | 同上 | ✅ 是 |
| 右侧 | USB-C | 仅数据传输 + 关机对外充电（当充电宝用） | ❌ 否 |

官方规格与评测均写明左侧两口的 "PD + DP + USB 3.2 Gen1" 组合，DP 输出标称 4K@60Hz。
参考：
- 联想官方产品页（接口描述）：<https://item.lenovo.com.cn/product/1008173.html>
- 官方介绍（接口段落："左侧有两个全功能 USB Type-C 接口，支持 PD 充电、DP 视频输出（4K@60Hz）及 USB 3.2 Gen1"）：<https://www.bilibili.com/opus/396565467296320628>
- 用户手册（"电源接口 / USB-C 接口(2)：连接外接显示屏、存储设备或数据设备"）：<http://www.shturl.cc/f7829a9d1e9a8f6a5268d6747106150e>

## 2. macOS 侧证据：核显已带两个 DP 通道

USB-C 的 DP Alt Mode 在 macOS 里由核显 framebuffer 的 connector 决定。本机实测：

```bash
ioreg -rc AppleIntelFramebuffer -d 1 | grep -E '"connector-type"|"port-number"'
```

输出（原始记录见 `evidence/10-connectors.txt`）：

```
"connector-type" = <02000000>   "port-number" = 0   # LVDS/eDP —— 内屏
"connector-type" = <00040000>   "port-number" = 5   # DP —— 左侧 USB-C 之一
"connector-type" = <00040000>   "port-number" = 6   # DP —— 左侧 USB-C 之二
```

`0x00000400` = DisplayPort。两个 DP connector 都在，说明 `AAPL,ig-platform-id = 03009B3E`
（+ `device-id 9B3E0000` / `-igfxblt`）下核显已经把两条 DP 通道暴露出来，
**插上支持 DP Alt Mode 的转接设备即可出画面**。

## 3. 实战结论与记录状态

| 项目 | 状态 | 说明 |
|---|---|---|
| Type-C → 外接显示器出画面 | ✅ | 实机确认可输出视频信号 |
| 最高分辨率 / 刷新率 | ⚠️ | 未逐项记录（规格上限 4K@60Hz，实际以接入的显示器与线材为准） |
| 扩展（双屏不同内容）模式 | ⚠️ | 可识别外屏；排列/HiDPI 未逐项记录 |
| 镜像模式 | ⚠️ | 未逐项记录 |
| 外屏音频（DP/HDMI 音频） | ❓ | 未测 |
| 合上支架/竖屏 + 外屏组合 | ❓ | 未测 |
| 通过扩展坞同时出画面 + 有线网 + USB | ⚠️ | 扩展坞方案见 `docs/14`，网卡部分已验证可用路线 |

> 说明：本仓库不夸大成"全部测完"。能确定的写 ✅，没逐项测的写 ⚠️/❓，避免误导复刻者。

## 4. 怎么接（按成本从低到高）

1. **USB-C → HDMI 转接头 / 转接线**（必须写明支持 DP Alt Mode）
    cheapest，能出画面即可。买"USB-C 转 HDMI（支持 DP Alt Mode）"，不要买"USB 转 HDMI"（那是 DisplayLink，需要额外驱动）。
2. **USB-C 扩展坞（推荐）**：一个口同时出 HDMI + RJ45 有线网 + USB-A。
   有线网卡选 **RTL8156B（2.5G）**，macOS 免驱且走内核态 `com.apple.driver.usb.cdc.ncm`；
   RTL8153（千兆）也能免驱，但走用户态 `AppleUserECM`，CPU 占用偏高。详见 `docs/14`。
3. **USB-C → DP 线**：如果显示器有 DP 口，这条链路最少转换、兼容性最好。

插上后到 **系统设置 → 显示器** 会出现第二块屏，可选"扩展显示器"或"镜像内建显示器"。

## 5. 外屏不亮时的排查顺序

1. **确认插的是左侧两个口**（右侧口只传数据，永远不出画面）。
2. **确认转接设备支持 DP Alt Mode**，不是 DisplayLink/USB 显卡方案（那些需要厂商驱动，Sequoia 上大概率装不上）。
3. 换线换口试：左侧两个口都试一遍（对应 port 5 / port 6）。
4. 看核显是否仍在位：
   ```bash
   ioreg -rc AppleIntelFramebuffer -d 1 | grep '"connector-type"'
   ```
   若只剩 `02000000` 一个 connector，说明 config 被改过（`ig-platform-id` 或 `-igfxblt` 丢失），
   回到 `EFI/OC/config.plist` 核对 `AAPL,ig-platform-id = 03009B3E`、`device-id = 9B3E0000`。
5. 可尝试在 boot-args 加 `igfxonln=1`（WhateverGreen：强制所有接口在线），
   仅对"插上但系统认为未连接"的情形有效，本机**未验证**，属于最后手段。
6. 外屏黑屏但系统里能看到第二块屏 → 是分辨率/刷新率越界，先在系统设置里选一个保守分辨率（1080p60）。

## 6. 相关脚本

```bash
# 列出当前所有屏幕与可用分辨率/旋转档
~/Library/Scripts/rotate/displayplacer list

# 只改内屏，不动外屏（示例：回到 1600×1000）
~/Library/Scripts/rotate/mode.sh 4
```

> 注意：`mode.sh` 里是**按内屏 Persistent id 定点改**的，接外屏时不会误改外屏；
> 但如果外屏与会话的排列变化导致黑屏，用 `scripts/rotate/reset-display.sh` 盲操作救回。