# Lenovo YOGA Duet 2020 (82E9) · 黑苹果存档（macOS 15.8.5 + 26 Tahoe 双系统）

> 联想 **YOGA Duet IML 2020（82E9 / i5-10210U / 16GB / 三星 PM991a / 2160×1350 触屏）**
> 上的 OpenCore 配置、驱动取舍、踩坑过程与可复现脚本。
>
> 本仓库现在覆盖**两套系统并存**：
> **15.8.5 (24H350)** 是长期可用、几乎全功能的存档；
> **26.7.5 (25G450 / Darwin 25.6.0)** 是 2026-12 新装通的 Tahoe ——
> 无线、外放、触屏、触摸板、磁吸键盘全部可用，**拔键盘不再 panic**；
> 2026-12-30 起 26 侧改为 **AOAC 禁止 S3 + S0 深度空闲（Deep Idle）**，睡眠与合盖唤醒实测可用（`docs/23`）。
>
> 一套 EFI 带两个系统（kext 按内核版本分域），开机可用 USB 鼠标选系统、5 秒超时自动进默认。

---

```bash
git clone https://github.com/Aben8848/yoga-duet-2020-hackintosh.git
```

> 仓库同步更新于 <https://github.com/Aben8848/yoga-duet-2020-hackintosh>。三码已置占位值，克隆后按「五、快速开始」换成你自己的。

---

## 一、当前状态（实机实测，非"理论上"）

| 部件 | 15.8.5 | 26.7.5 Tahoe | 说明 |
|---|---|---|---|
| 核显 UHD 620 | ✅ | ✅ | `8086:9B41` → spoof `0x3e9b`；Metal 3，VRAM 1536MB |
| 亮度调节 | ✅ | ✅ | BrightnessKeys + `-igfxblt` |
| 触摸屏 | ✅ | ✅ | Wacom `WACF2200`（I2C0），手势正常 |
| 磁吸键盘 | ✅ | ✅ | Pogo Pin → USB 复合设备 → PS2/HID 通道 |
| 触摸板 | ✅ | ✅ | VoodooPS2 + VoodooInput |
| **拔掉键盘** | 正常 | ✅（**打了补丁**） | 26 上原本必 panic，见 `docs/17` |
| Wi-Fi | ✅ itlwm 2.3.0 + HeliPort | ✅ **ForbiddenItlwm 0.8.0（原生 Wi-Fi 接口）** | 见 `docs/18` |
| 蓝牙 | ✅ | ✅ | IntelBluetoothFirmware 2.5.0 |
| 耳机输出 | ✅ | ✅ | AppleALC 1.9.8，自动切换 |
| **内置扬声器（外放）** | ✅ COEF 守护 | ✅ **SimpleHDA 1.0.4 + AppleALC 协作 + 按需 COEF** | 见 `docs/19` |
| 电池 / 充电 | ✅ | ✅ | 137 循环，健康 88.2% |
| **睡眠 / 唤醒** | ⚠️ 受限 | ✅ **Deep Idle 可用** | 26 侧 `_S3`→`XS3` + `SSDT-DeepIdle` 绕开 PM991a 掉链路；合盖/空闲各验两次无 panic（`docs/23`） |
| 冷启动（关机再开） | ⚠️ 要试几次 | ⚠️ 同上 | 同一根因，配置层无解 |
| HiDPI 缩放 | ✅ 960×600 | 待复刻 | 26 上还没做 EDID override |
| USB-C 视频输出 | ✅ | 待复刻 | 核显已暴露 2 个 DP connector（`docs/13`） |
| **摄像头（前 / 后）** | ✅ | ✅ | **两路都是 USB UVC，原生驱动**（`com.apple.UVCService`）；AVFoundation 枚举 2 设备，最高 2592×1944@30，见 `docs/22` |
| 读卡器 / 指纹 | ❌ | ❌ | 无 macOS 驱动 |

> 两套系统是**同一份 EFI** 引导的：合并配置见 [`EFI-双系统/`](EFI-双系统/README.md)，驱动靠 `MinKernel/MaxKernel` 分域，完整二进制在 Release 附件里。
| 隔空投送 / 接力 | ❌ | ❌ | itlwm 系无 AWDL（`docs/14`） |

> 逐项验证方式与"未验证清单"见 **`docs/11-验证记录.md`**；26 的实测基线见 **`evidence/14`–`evidence/17`**。

## 二、截图（15.8.5 时代，26 截图待补）

![显示器](screenshots/01-display.png)
![声音](screenshots/02-sound-output.png)
![蓝牙](screenshots/03-bluetooth.png)
![触控板](screenshots/04-trackpad.png)
![终端-音频](screenshots/05-terminal-audio.png)
![终端-kext](screenshots/06-terminal-kexts.png)
![终端-显示](screenshots/07-terminal-display.png)
![终端-电源](screenshots/08-terminal-power.png)

## 三、硬件基线

| 部件 | 参数 | ID |
|---|---|---|
| 机型 | Lenovo YOGA Duet IML 2020，**82E9** | — |
| BIOS | ERCN24WW（第一台 ERCN20WW，两版均可引导） | — |
| CPU | Intel Core i5-10210U（Comet Lake-U，4C8T） | `8086:9B41` |
| 内存 | 16GB LPDDR4x 板载 | — |
| 屏幕 | 13" 2160×1350（16:10），CSOT `LEN8290` | EDID `0x0e6f:0x1301` |
| 核显 | Intel UHD Graphics（Comet Lake GT2） | `8086:9B41` → `0x3e9b` |
| 无线 + 蓝牙 | Intel AX201（CNVio2） | `8086:02F0` / `8087:0026` |
| 声卡 | Realtek ALC287 | `10EC:0287` |
| 硬盘 | Samsung PM991a `MZALQ512HALU-000L2`（M.2 2242） | `144D:A809` |
| 触屏 | Wacom `WACF2200`，挂 I2C0 | `PNP0C50` |
| GPIO | Intel Cannon Lake-LP | `INT34BB` |
| USB | Comet Lake-U xHCI | `8086:02ED` |

**机型伪装**：15.8.5 用 `MacBookPro16,3`；26 用 `MacBookPro16,1`（`Mac-E1008331FDC96864`）。
做双系统合并配置时统一用 `16,1`（两系统都支持），三码不变。

## 四、仓库结构

```
.
├── README.md
├── CHANGELOG.md
├── 发布说明.md                     # 怎么推到 GitHub（含 PAT 用法）
├── EFI/                            # ★ 15.8.5 的完整可启动 EFI（含二进制）
│   ├── BOOT/BOOTx64.efi
│   └── OC/{ACPI,Drivers,Kexts,Resources,Tools,config.plist,OpenCore.efi}
├── EFI-双系统/                      # 15.8.5 + 26 共用的合并 EFI（脱敏；kexts 按清单自备）
│   ├── BOOT/BOOTx64.efi
│   ├── config.plist                # MinKernel/MaxKernel 分域 + IOHIDFamily 补丁 + Timeout 5
│   └── OC/{ACPI,Drivers,Kexts/清单.md,OpenCore.efi}
├── EFI-Tahoe-单系统-20261230/       # ★★ 推荐：26 单系统 + AOAC 禁 S3 + Deep Idle（脱敏；kexts 按清单自备）
│   ├── README.md                   # 三处差异、勿改清单、全文件 sha256、装回步骤
│   ├── BOOT/BOOTx64.efi
│   ├── OC/config.plist             # 含 _S3→XS3 补丁、SSDT-DeepIdle、SysReport=false
│   └── OC/{ACPI,Drivers,Kexts/清单.md,OpenCore.efi}
├── docs/
│   ├── 01-硬件与BIOS.md
│   ├── 02-安装与引导.md
│   ├── 03-触屏与输入.md
│   ├── 04-无线与蓝牙.md
│   ├── 05-声卡与外放.md            # ★ ALC287 功放 COEF（15.8.5）
│   ├── 06-三星PM991a.md            # ★ 掉 PCIe 链路：两套系统共同的硬伤
│   ├── 07-电源与关机掉电.md
│   ├── 08-故障排查.md
│   ├── 09-显示-HiDPI与旋转.md
│   ├── 10-性能与功耗.md
│   ├── 11-验证记录.md
│   ├── 12-复刻检查清单.md
│   ├── 13-外接显示与TypeC视频输出.md
│   ├── 14-WiFi替代方案.md
│   ├── 15-升级到macOS26-Tahoe.md   # ★ 26 装机三个卡点（机型不兼容 / 安装器已损坏 / 驱动失效）
│   ├── 16-双系统引导-15.8与26共存.md  # ★ 一套 EFI 两套系统、无键盘怎么选系统
│   ├── 17-拔键盘panic-IOHIDFamily补丁.md  # ★ 79 字节补丁，26 必须打
│   ├── 18-Tahoe-无线-ForbiddenItlwm.md
│   ├── 19-Tahoe-外放-SimpleHDA与ALC287.md
│   ├── 20-散热与电池优化.md         # ★ 风扇在 macOS 侧不可见的实测与 YogaSMC 路径
│   ├── 21-EFI变更清单-15.8到26.md   # ★ 照着改就能得到 26 合并配置
│   ├── 22-摄像头-UVC原生可用.md    # ★ 更正旧结论：前/后摄都是 UVC，原生可用
│   └── 23-睡眠与唤醒-S3掉盘到DeepIdle.md  # ★ 26 睡眠/合盖 awake panic 的治本方案（AOAC + Deep Idle）
├── screenshots/
├── evidence/
│   ├── 01–13 …                     # 15.8.5 时代的命令原始输出
│   ├── 14-kexts-tahoe26.txt        # 26 实际加载的第三方 kext（含版本）
│   ├── 15-bootargs-and-base-tahoe26.txt
│   ├── 16-panic-iohid-didterminate.txt
│   ├── 17-power-battery-tahoe26.txt
│   ├── 18-cameras-tahoe26.txt      # 两路 UVC 的枚举与格式
│   └── 19-sleep-aoac-deepidle-20261230.txt   # 改前 S3 失败与改后 Deep Idle 唤醒的原始日志
├── scripts/
│   ├── alc287-amp.sh               # 写功放 COEF（按需版：没在播就退出）
│   ├── install-alc287-amp.sh       # 装成 LaunchAgent（RunAtLoad --force + 每 2 秒按需）
│   ├── check-hid-patch.sh          # 校验 IOHIDFamily 补丁定位 + 回看 panic
│   ├── camera-check.sh             # 枚举摄像头（AVFoundation，只读，不弹权限）
│   ├── sleep/
│   │   ├── sleeplog.py             # 扫 pmset 日志，记录每次睡眠/唤醒/失败
│   │   └── install-sleeplog.sh     # 装成 LaunchAgent（每 60 秒追加到 ~/Library/Logs/sleeplog/）
│   ├── hidpi/ rotate/              # 15.8.5 时代的显示相关脚本
│   ├── power/
│   │   ├── battery-watch.sh        # 判定"插着电却在掉电"
│   │   ├── thermal-battery-check.sh # 只读体检（风扇/温度/电池/唤醒源）
│   │   ├── battery-saving.sh       # 省电设置（需 root，自带还原）
│   │   └── enable-yogasmc.sh       # 打开 YogaSMC 看风扇（改 EFI，自备份）
│   └── efi/
│       └── deploy-dualboot-efi.sh  # 把合并 EFI 写入内建 ESP（备份 + 校验 + 回滚）
└── tools/
    ├── alc-verb
    └── displayplacer
```

> 26 单系统的 EFI 现已在 **`EFI-Tahoe-单系统-20261230/`** 发布（config + ACPI + Drivers + kext 清单，
> 二进制 config 已脱敏；kext 体量大不入仓，按清单自备，完整包在 Release 附件）。
> 15.8.5 与双系统两份 EFI 保留作归档。

## 五、快速开始

### 只想要 15.8.5（最省事）

1. **换三码**：`EFI/OC/config.plist` 的 `SystemSerialNumber / MLB / SystemUUID / ROM` 用
   [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) 生成自己的（别抄别人的）；
2. **写 U 盘 / 写 ESP**：`EFI/` 整个放进 EFI 分区（FAT32）；
3. **BIOS**：关 Secure Boot、关 Always On USB、NVMe=AHCi、关 Fast Boot；
4. **装完跑一次外放补丁**：`sudo bash scripts/install-alc287-amp.sh`；
5. 想要字大且锐利：`sudo bash scripts/hidpi/install-hidpi-override.sh` 然后 `~/Library/Scripts/rotate/mode.sh 1`。

### 想上 26 Tahoe / 做双系统

1. 先读 `docs/15`（三个卡点）→ `docs/21`（改哪些东西）→ `docs/16`（怎么选系统）；
2. 机型改 `MacBookPro16,1`，**再**抹盘装 26；
3. 装完按 `docs/18` 换无线、按 `docs/19` 修外放；
4. 加 `docs/17` 的 79 字节补丁（否则一拔键盘就重启）；
5. 合并配置写内建 ESP：`sudo bash scripts/efi/deploy-dualboot-efi.sh <合并EFI目录>`。

完整流程照 **`docs/12-复刻检查清单.md`** 打勾。

## 六、最容易卡住的点（本仓库的核心价值）

### 1. 26 安装器：先"不兼容"，再"已损坏"

`MacBookPro16,3` 不在 Tahoe 支持列表 → 报"此计算机与 macOS 不兼容"，连抹盘界面都进不去；
改成 `MacBookPro16,1` 后遭遇"安装器已损坏"，真因是 `SharedSupport.dmg` **必须是带 UDIF footer 的 pkgdmg**。
→ `docs/15`

### 2. 26 上拔磁吸键盘必 panic（已修）

`Kernel trap type 14`，`CR2=0x48`，RIP 落在 `IOHIDDevice::didTerminate +0x1e` —— `_reserved` 已被置空仍去解引用。
解法是 OC `Kernel→Patch` 注入 79 字节 Find/Replace，跳到父类入口。
→ `docs/17`（含完整十六进制、定位校验脚本 `scripts/check-hid-patch.sh`）

### 3. 26 上 itlwm 2.3.0 直接失效

不出接口、HeliPort 也连不上。换 `ForbiddenItlwm 0.8.0-alpha.2`（Tahoe 构建）后**系统 Wi-Fi 面板直接可用**，
`en0` 变成标准 `Wi-Fi` 端口，**不再需要 HeliPort**。
→ `docs/18`

### 4. 26 上外放没声 ≠ 驱动没装好

`AppleALC` 单独用只有耳机。需要 `SimpleHDA 1.0.4` 补上功放使能 + 继续写 COEF；
并把"每 2 秒无条件写 15 条"改成"只在实际播放时写"（0.128s → 0.02s/次）。
→ `docs/19`

### 5. 双系统：一套 EFI 带两套系统

OpenCore **不能**在选单里切 `config.plist`。做法是 kext 按 `MinKernel/MaxKernel` 分域
（itlwm ≤24.99.99、ForbiddenItlwm/SimpleHDA ≥25.0.0），SMBIOS 统一 16,1。
无键盘选系统：**触摸屏在 UEFI 阶段不可用**（只有 I2C HID，固件不认），**USB 鼠标可以**，
再加 **5 秒超时 + `bless --setBoot`** 定默认。
→ `docs/16`

### 6. 风扇：macOS 侧根本看不见

`F0Ac/F0Tg/FNum/TC0P…` 全部为空，Macs Fan Control / iStat 装了也读不到；风扇由 EC 自管。
想"看见并控制"只能上 YogaSMC（本机 `VPC2004` / `IDEA2004` 都在，前提满足）。
→ `docs/20`

### 7. 三星 PM991a 会 75 秒写超时 + 掉 PCIe 链路

`PC711ProbeForce` 必须抢在 `AppleNVMe` 前接管；链路掉线（冷启动重试、合盖睡觉醒 panic）在 **S3 路径上配置层无解**。
26 上这个自制 kext 未被加载（NVMe 由 Apple 原生驱动接管），26 当天也出现过 link down panic —— 换 2242 盘仍是治本。
→ `docs/06`、`docs/21`

### 8. 26 上"屏幕一黑就再也醒不了" = 盘在 S3 恢复时掉总线

不是驱动装错，也不是 USB 问题。`pmset -g log` 里定格在
`Failure during wake: RP09(IONVMeController)`，panic 串是
`PCI link down ... VID=0xffff DID=0xffff @IONVMeController.cpp:5848`。
`NVMeFix`、`pci-aspm-default=0`、关 dark wake、关 PowerNap、BIOS 关 ASPM/LTR 全部无效 ——
盘在 macOS 插手前就掉了。AOAC 机型本就不该有 S3，所以做法是**让系统别用 S3**：
`_S3`→`XS3` 改名 + `SSDT-DeepIdle`（`LPS0`/`LXEN` 返回 1），睡眠改走 S0 深度空闲，
NVMe 不掉链路，唤醒 1～3 秒。
→ `docs/23`、`evidence/19`、`EFI-Tahoe-单系统-20261230/`

## 七、版本清单

| 组件 | 15.8.5 | 26.7.5 |
|---|---|---|
| macOS | 15.8.5 (24H350) / Darwin 24.6.0 | **26.7.5 (25G450) / Darwin 25.6.0** |
| 机型伪装 | MacBookPro16,3 | **MacBookPro16,1** |
| OpenCore | 1.0.x（`LauncherOption=Full`） | 同 |
| Lilu | 1.7.3 | 1.7.3 |
| VirtualSMC / SMCBatteryManager / SMCProcessor / SMCSuperIO | 1.3.9 | 1.3.9 |
| WhateverGreen | 1.7.2 | 1.7.2 |
| AppleALC | 1.9.8（layout 11） | 1.9.8（`layout-id 7` / `alc-layout-id 11`） |
| **SimpleHDA** | — | **1.0.4** |
| VoodooI2C / VoodooI2CHID / VoodooInput | 2.9.1 / 1.0 / 1.1.7 | 2.9.1 / 1 / 1.1.7 |
| VoodooPS2Controller | 2.3.8 | 2.3.8 |
| 无线 | itlwm 2.3.0 + HeliPort | **ForbiddenItlwm 0.8.0-alpha.2**（无客户端） |
| IntelBluetoothFirmware / IntelBTPatcher | 2.5.0 | 2.5.0 |
| BlueToolFixup | 2.7.3 | 2.7.3 |
| NVMeFix | 1.1.4 | 1.1.4 |
| PC711ProbeForce | 1.8.2（自制，已加载） | 未加载（Apple 原生接管） |
| IOHIDFamily 补丁 | 不需要 | **79 字节补丁（MinKernel 25.0.0）** |

boot-args（15.8.5）：`-v debug=0x100 keepsyms=1 -igfxblt alcverbs=1`

boot-args（26）：`-v debug=0x100 keepsyms=1 -igfxblt alcverbs=1 -ibtcompatbeta revpatch=sbvmm -alcbeta -itlawdloff itlwm_he=1`

> `alcverbs=1` 是外放补丁的前提（两套系统都不可去掉）；稳定后可去掉 `-v`。

## 八、验证与遗留

- 已实测并留命令输出的：显示/显卡、亮度、触屏、键盘、触摸板、Wi-Fi、蓝牙、耳机、外放、**摄像头（前/后）**、电池、充电、
  NVMe、HiDPI、USB-C 视频输出（15.8.5）；26 上另加 kext 基线、boot-args、拔键盘 panic 与补丁、
  电池与散热基线（`evidence/14`–`17`）。
- **已知受限**：原装 PM991a 掉 PCIe 链路 → 冷启动仍需重试；**睡眠侧已在 26 上绕开**（AOAC 禁 S3 + Deep Idle，
  合盖/空闲各验两次、接电/电池都过，无 `Failure`、无新 panic）。15.8.5 侧未改。
- **26 待做**：HiDPI override、旋转、USB-C 视频输出复测、竖屏触屏坐标；**整夜（8 h+）睡眠掉电与稳定性**待观察。

## 九、免责声明

- 黑苹果是非官方安装方式，**不保证稳定与安全**，重要数据请自行备份。
- 仓库内 kext 版权归原作者（Acidanthera 系、OpenIntelWireless、VoodooI2C、ForbiddenItlwm、SimpleHDA 等），
  本仓库只做**版本固定与归档**，请以官方发布为准。
- `config.plist` 中三码已置空/替换，**请勿直接使用**，更不要拿去登录他人 iCloud。
- 文档与脚本采用 MIT 许可，见 `LICENSE`。

## 十、致谢

- [Acidanthera](https://github.com/acidanthera)：OpenCore / Lilu / AppleALC / VirtualSMC / WhateverGreen / NVMeFix / VoodooPS2
- [OpenIntelWireless](https://github.com/OpenIntelWireless)：itlwm / HeliPort / IntelBluetoothFirmware
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C)：触屏与 GPIO
- ForbiddenItlwm、SimpleHDA：Darwin 25 上的无线与外放方案
- [jakehilborn/displayplacer](https://github.com/jakehilborn/displayplacer)：分辨率与旋转命令行
- deepin 社区 & 远景论坛同机型贴：ALC287 功放 COEF、IOHIDFamily 补丁的线索
