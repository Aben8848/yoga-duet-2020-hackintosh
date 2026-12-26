# 14 · Wi-Fi 现状与替代上网方案

> 本机无线是 **Intel AX201（`8086:02F0`，CNVio2）+ itlwm 2.3.0 + HeliPort**：
> **能正常上网**，但走的是 `IOEthernet` 而不是 `IO80211`，所以：
> 系统设置里"Wi-Fi"开关显示为关闭（正常现象，用菜单栏 HeliPort 连接）、
> **没有 AWDL → 隔空投送 / 接力 / 通用剪贴板 / 个人热点 全部不可用**。
>
> 这份文档把"想换一种上网方式 / 想要隔空投送"的所有现实路线列清楚，
> 每条都注明**代价**和**是否本机验证过**，不做"应该可以"的臆测。

---

## 1. 现状：itlwm 的边界在哪

| 项目 | 表现 | 原因 |
|---|---|---|
| 上网（2.4G / 5G） | ✅ 正常 | itlwm 以以太网方式驱动网卡 |
| 系统原生 Wi-Fi 菜单 | ❌ 不出现可用网络 | 没有走 `IO80211`（Airport 框架） |
| 连接方式 | HeliPort 客户端 | itlwm 必须配 HeliPort |
| 安装器 / 恢复模式里上网 | ❌ | 那时没有 HeliPort |
| 定位服务（Wi-Fi 定位） | ⚠️ 受限 | 同上 |
| 隔空投送 / 接力 / 热点 / 通用剪贴板 | ❌ | 缺 AWDL 接口（`awdl0`） |
| 睡眠唤醒后重连 | ⚠️ | 偶发需在 HeliPort 里重连 |

两种 Intel 方案二选一，**不可同时加载**：

- `itlwm.kext` + HeliPort（本机现状）：跨系统版本通用、可连隐藏 SSID、网页打开更快；要客户端。
- `AirportItlwm.kext`：走原生框架，菜单栏直接连、安装器里也能用；但**每个 macOS 大版本要单独的编译版**。

参考：<https://hpglw.com/docs/heliport/>

## 2. 方案总览（先看表）

| 方案 | 能上网 | 隔空投送 | 需要关 SIP | 花钱 | 本机验证 |
|---|---|---|---|---|---|
| A. 保持 itlwm + HeliPort | ✅ | ❌ | 否 | 0 | ✅ 已验证（现状） |
| B. 换 `AirportItlwm`（社区 fork） | ✅ | ⚠️ 部分 fork 报告可用 | 否 | 0 | ❌ 未验证 |
| C. 换博通 BCM94360NG / DW1560 | — | — | — | 80~200 元 | ❌ **本机不可行**（见 3.3） |
| D. USB Wi-Fi 网卡（RTL8812BU / 8821CU 等） | ✅ | ❌ | **是（必须全关）** | 50~150 元 | ❌ 未验证 |
| E. USB-C 转 RJ45 有线网（RTL8156B） | ✅ | ❌ | 否 | 50~120 元 | ⚠️ 免驱路线明确，未插过实测 |
| F. 手机共享网络（iPhone USB / 蓝牙 PAN） | ✅ | ❌ | 否 | 0 | ⚠️ 未实测 |
| G. 随身 Wi-Fi / 旅行路由器无线中继 | ✅ | ❌ | 否 | 100 元起 | ⚠️ 通用做法，未实测 |

**一句话建议**：
- 只要稳定上网 → **A（现状）+ E 当有线备份**，最省事、不动 SIP。
- 想要隔空投送/接力 → 先试 **B**（免费、可回退），不行再考虑换机方案；**C 在本机硬件上做不到**。

## 3. 逐条说明

### 3.1 方案 A：保持现状（推荐做基线）

```bash
# HeliPort 设为登录自启（菜单栏常驻）
# 系统设置 → 通用 → 登录项 → 添加 HeliPort
```

优点：零成本、EFI 不动。缺点：没有 AWDL 那套联动功能。
**任何改动前先备份 `EFI/`**，见 `docs/02`。

### 3.2 方案 B：换成 AirportItlwm（免费、可回退）

官方 OpenIntelWireless 的 `AirportItlwm` 没有跟进 Sequoia，所以官方 release 里找不到 15.x 版本；
社区有 fork 专门编译 Sequoia / Tahoe 版本（例如 jzrodriguez98 的 itlwm fork，Release 里按系统版本分开发布），
部分用户报告在较新版本上**能双向隔空投送**。

- 参考讨论：<https://www.insanelymac.com/forum/topic/363312-airportitlwm-for-macos-sequoia-and-tahoe/>
- 操作要点：
  1. 备份 `EFI/OC/Kexts/itlwm.kext` 与 `config.plist`；
  2. 用对应 Sequoia 的 `AirportItlwm.kext` 替换 `itlwm.kext`（**只留一个**），Kernel 里 `BundlePath` 改名；
  3. 卸载 HeliPort（不再需要）；
  4. 保留 `IntelBluetoothFirmware` + `BlueToolFixup` + `IntelBTPatcher`，注意 kext 顺序：
     Lilu → IntelBluetoothFirmware → BlueToolFixup → IntelBTPatcher → AirportItlwm。
- 风险：fork 版本质量参差、小版本升级后可能失效；出现"能连但没网 / 睡眠后掉网"就回退到 A。
  本机**未验证**，属于"值得试一次"的路线。

### 3.3 方案 C：换博通卡 —— 本机硬件上不成立

AX201 是 **CNVio2**（Intel CNVi 专用通道，走 `_SB.PCI0.CNVI`），
而 BCM94360NG / DW1560 这类博通卡走的是 **PCIe 通道**（`_SB.PCI0.RP0X.PXSX`）。
两者协议与针脚定义完全不同，**插上去系统根本不认**（Windows 下也不认），不是屏蔽针脚能解决的；
真要换只能主板级飞线（拆读卡器芯片走 PCIe + 飞一根 USB 给蓝牙），对这台机器不现实。

- 参考：远景论坛 "关于板载 AX201 AX211 CNVI 协议网卡更换的问题" <https://bbs.pcbeta.com/viewthread-2008299-1-1.html>
- Dortania 无线网卡选购表（确认 BCM94360NG 是 A+E Key PCIe 卡，不是 CNVi）<https://dortania.github.io/Wireless-Buyers-Guide/types-of-wireless-card/m2.html>

> 结论：**别买博通卡**。这也是很多同机型教程里"换网卡"一节直接跳过 YOGA Duet 的原因。

### 3.4 方案 D：USB Wi-Fi 网卡（要付 SIP 代价）

社区驱动现状（2026-12 可查）：

- **chris1111 / Wireless USB OC Big Sur Adapter（V17 / V18）**：声明支持 **macOS Sequoia 15**（以及 Tahoe 26），
  实测可用型号含 Archer T2U Plus / T3U / T4U、Cudy WU1400、EDIMAX EW-7611UCB 等（多为 RTL8812BU / 8821CU / 8192EU 系）。
  **硬性要求：`csrutil disable` 完全关闭 SIP + `SecureBootModel` 置 Disabled + 关 Gatekeeper。**
  <https://chris1111.github.io/Wireless-USB-OC-Big-Sur-Adapter/>
- **chris1111 / macOS-RTL-WIFI**：单 kext 方案，站模式、WPA2-Personal，白名单目前只认两个 USB ID
  （`2357:012D` T3U / `0BDA:C811` 8811CU）。
  <https://github.com/chris1111/macOS-RTL-WIFI>
- 还有社区在做的 `RealtekWiFi` 原生 kext（T3U / 8811CU），仍属测试阶段。

**代价**：本机 SIP 是 **enabled**，为了一个 USB 网卡去关 SIP，会连带影响系统完整性与部分功能。
所以这条只建议在"临时救急、且愿意事后恢复 SIP"时使用。买之前**认准 USB ID**，不要只看商品名。

### 3.5 方案 E：USB-C 转 RJ45 有线网（最省心的第二条腿，推荐）

macOS 原生支持 USB CDC-NCM 网卡，**插上就通，不用装驱动、不用动 SIP**：

| 芯片 | 速率 | macOS 驱动 | 表现 |
|---|---|---|---|
| **RTL8156 / RTL8156B** | 2.5G | `com.apple.driver.usb.cdc.ncm`（内核态） | ✅ 免驱，CPU 占用低，**首选** |
| RTL8153 | 1G | `com.apple.DriverKit.AppleUserECM`（用户态） | ✅ 能用，CPU 占用偏高，偶尔唤醒掉网 |
| ASIX AX88179 | 1G | 需厂商驱动 | ❌ 不建议 |

- 芯片说明与实测反馈：<https://v2ex.com/t/989359>、<https://www.chiphell.com/thread-2547363-1-1.html>
- 买"USB-C 转 2.5G 网口（RTL8156B）"，几十块钱，插左侧全功能口即可；
  若买**扩展坞**，选带 RJ45(8156B) + HDMI 的，一个口同时解决 **外接屏（见 `docs/13`）+ 有线网**。
- 限制：有线网同样**没有 AWDL**，隔空投送依然不可用（那不是网络问题，是无线框架问题）。

> **供电注意（本机实测踩过）**：不要把充电器插在扩展坞的 PD 直通口上再喂给 Mac。
> 坞会吃掉功率预算，结果"AC 已连接、显示充电中、电量却在掉"（实测 9 分钟 −87 mAh）。
> 正确做法：**充电器直插左侧口，坞插另一个左侧口**；换坞后用
> `bash scripts/power/battery-watch.sh 180` 复测一次（详见 `docs/07` 第 7 节）。

### 3.6 方案 F：手机共享网络

| 方式 | 可行性 | 备注 |
|---|---|---|
| iPhone USB 共享（信任此电脑） | ⚠️ 大概率可用 | 系统原生识别为 "iPhone USB" 网络接口；本机未实测 |
| iPhone 蓝牙 PAN 共享 | ⚠️ 可尝试 | AX201 蓝牙已驱动（`IntelBluetoothFirmware`），配对后"连接网络" |
| iPhone 个人热点（Wi-Fi 连接） | ✅ 逻辑上可行 | itlwm 作为普通 Wi-Fi 客户端连热点即可，未实测 |
| 安卓 USB 共享（RNDIS） | ❌ 不可用 | macOS 不原生支持 RNDIS，`HoRNDIS` 是内核扩展，Sequoia + SIP 下装不上 |
| 安卓 蓝牙 PAN / 热点 Wi-Fi | ⚠️ 可尝试 | 同上，走蓝牙或普通 Wi-Fi 客户端 |

### 3.7 方案 G：随身 Wi-Fi / 旅行路由器中继

把上游 Wi-Fi（或 4G/5G 卡）在路由器侧转成有线/独立 SSID 给本机，
适合"要稳定 + 多设备 + 不想动系统"的场景；本质与方案 E 相同（本机只当有线/普通 Wi-Fi 客户端）。

## 4. 决策速查

```
只求能上网 ──────────────► A（现状）或 E（有线，免驱，最稳）
想彻底摆脱 HeliPort ────► B（AirportItlwm 社区版，可回退）
要隔空投送/接力 ────────► B 先试；C 在本机不可行；D 要关 SIP，不建议
临时救急（无 Wi-Fi）───► F（手机共享）> G（随身 Wi-Fi）> D（USB 网卡）
```

## 5. 变更前的安全动作

1. 备份 EFI：`cp -R /Volumes/EFI/EFI ~/Desktop/EFI-backup-$(date +%m%d)`
2. 记录当前可用状态：`ioreg -l | grep -i airport`、`system_profiler SPNetworkDataType`
3. 每次只改一项（kext / config / 硬件），改完立刻验证上网 + 睡眠唤醒；
4. 出问题用 U 盘 EFI 进系统回退（U 盘里那份 EFI 与内置盘同源，见 `docs/02`）。