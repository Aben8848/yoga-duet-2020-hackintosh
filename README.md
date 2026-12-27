# Lenovo YOGA Duet 2020 (82E9) · macOS Sequoia 15.8.5 黑苹果完整存档

> 联想 **YOGA Duet IML 2020（82E9 / i5-10210U / 16GB / 三星 PM991a / 2160×1350 触屏）**
> 在 **macOS 15.8.5 (24H350)** 下的 OpenCore 配置、驱动取舍、踩坑过程与全部可复现脚本。
>
> 两台同型号实机跑通。本仓库是第二台的最终可用状态：
> **触摸屏、磁吸键盘、触摸板、Wi-Fi、蓝牙、耳机、内置扬声器（外放）、亮度、电池、关机断电全部可用**，
> 屏幕已开 HiDPI 缩放，**左侧 Type-C 可外接显示器（DP Alt Mode）**，开机不依赖 U 盘。

---

```bash
git clone git@github.com:Aben8848/yoga-duet-2020-hackintosh.git   # 或 https://github.com/Aben8848/yoga-duet-2020-hackintosh.git
```

> 仓库同步更新于 <https://github.com/Aben8848/yoga-duet-2020-hackintosh>。三码已置占位值，克隆后按「五、快速开始」第 1 步换成你自己的。

---

## 一、当前状态（实机实测，非"理论上"）

| 部件 | 状态 | 说明 |
|---|---|---|
| 核显 UHD 620 | ✅ | `8086:9B41` → spoof `0x3e9b`；Metal 3，VRAM 1536MB |
| 亮度调节 | ✅ | BrightnessKeys + `-igfxblt`，快捷键与滑块都可用 |
| 触摸屏 | ✅ | Wacom `WACF2200`（I2C0），单指/多指手势正常 |
| 磁吸键盘 | ✅ | Pogo Pin → PS2 通道 |
| 触摸板 | ✅ | VoodooPS2 + VoodooInput，手势正常 |
| Wi-Fi | ✅ | Intel AX201 + itlwm 2.3.0 + HeliPort |
| 蓝牙 | ✅ | IntelBluetoothFirmware 2.5.0；蓝牙鼠标/音箱可用 |
| 耳机输出 | ✅ | AppleALC 1.9.8，`layout-id = 11`，自动切换 |
| **内置扬声器（外放）** | ✅ | **ALC287 功放 COEF 补丁 + 常驻守护**，见 `docs/05` |
| 电池 / 充电 | ✅ | SMCBatteryManager；137 循环，容量 ≈88% |
| 关机彻底断电 | ⚠️ | `FixShutdown=true` 已设；**8 小时静置复测待做** |
| **冷启动（关机后再开）** | ⚠️ **受限** | 要试 3–6 次才进系统，根因是原装 PM991a 掉 PCIe 链路，非配置问题，见 `docs/06` 第 8–11 节 |
| 睡眠 | ⚠️ **受限** | 合盖睡觉醒会 panic（同一根因）。已关 `PowerTimeoutKernelPanic`、`standby/autopoweroff/powernap=0`；日常建议拔坞后关机 |
| HiDPI 缩放 | ✅ | 起用 960×600（背板 1920×1200）；也可回 1600×1000，`docs/09` |
| **USB-C 视频输出** | ✅ | 左侧两个全功能口支持 DP Alt Mode，实机可出画面；核显已暴露 2 个 DP connector，`docs/13` |
| 有线网（USB-C 转 RJ45） | ⚠️ | RTL8156B 免驱（`cdc.ncm`）路线明确，未插过实测，`docs/14` |
| 手动旋转（横/竖） | ⚠️ | `0→90` **需重启生效**，`90→0` 即时；无自动旋转 |
| 摄像头 / 读卡器 / 指纹 | ❌ | 无 macOS 驱动 |
| 隔空投送 / 接力 | ❌ | itlwm 不支持 AWDL（替代方案见 `docs/14`） |

> 逐项验证方式与"未验证清单"见 **`docs/11-验证记录.md`**。

## 二、截图

显示器：已识别内屏并给出分辨率列表（原生 2160×1350）。

![显示器](screenshots/01-display.png)

声音：默认输出为 `内置扬声器`（Internal Speakers），48kHz / 2ch —— 外放真的在工作。

![声音](screenshots/02-sound-output.png)

蓝牙：AX201 正常驱动，已配对鼠标与耳机。

![蓝牙](screenshots/03-bluetooth.png)

触控板：VoodooPS2 + VoodooInput，手势齐全。

![触控板](screenshots/04-trackpad.png)

外放守护进程在跑，`alc-verb` 可读写 vendor 节点 `0x20` 的 COEF：

![终端-音频](screenshots/05-terminal-audio.png)

23 个第三方 kext 全部加载：

![终端-kext](screenshots/06-terminal-kexts.png)

HiDPI 生效状态（`Resolution 960x600 / Scaling on`，`UI Looks like 960x600`）：

![终端-显示](screenshots/07-terminal-display.png)

电池与电源策略：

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
| 无线 + 蓝牙 | Intel AX201 | `8086:02F0` / `8087:0026` |
| 声卡 | Realtek ALC287 | `10EC:0287` |
| 硬盘 | Samsung PM991a `MZALQ512HALU-000L2`（M.2 2242） | `144D:A809` |
| 触屏 | Wacom `WACF2200`，挂 I2C0 | `PNP0C50` |
| GPIO | Intel Cannon Lake-LP | `INT34BB` |
| USB | Comet Lake-U xHCI | `8086:02ED` |

## 四、仓库结构

```
.
├── README.md
├── CHANGELOG.md
├── LICENSE                        # MIT（文档与脚本）；第三方 kext 归原作者
├── EFI/                           # 可直接使用的 OpenCore（config 已脱敏）
│   ├── BOOT/BOOTx64.efi
│   └── OC/{ACPI,Drivers,Kexts,Resources,Tools,config.plist,OpenCore.efi}
├── docs/
│   ├── 01-硬件与BIOS.md
│   ├── 02-安装与引导.md            # 含"不依赖 U 盘"落地方法
│   ├── 03-触屏与输入.md            # VoodooI2C / VoodooInput 冲突
│   ├── 04-无线与蓝牙.md
│   ├── 05-声卡与外放.md            # ★ ALC287 功放 COEF（本仓库核心）
│   ├── 06-三星PM991a.md            # ★ 75 秒超时、kalloc panic、PCIe 链路掉线、换盘清单
│   ├── 07-电源与关机掉电.md
│   ├── 08-故障排查.md
│   ├── 09-显示-HiDPI与旋转.md      # ★ EDID override、旋转半即时
│   ├── 10-性能与功耗.md
│   ├── 11-验证记录.md
│   ├── 12-复刻检查清单.md          # 照着打勾即可复刻
│   ├── 13-外接显示与TypeC视频输出.md  # ★ 哪些口能出画面、connector 证据、排查顺序
│   └── 14-WiFi替代方案.md          # ★ itlwm 边界、换卡可行性、有线/手机共享路线
├── screenshots/                   # 本机实拍（见上）
├── evidence/                      # 命令原始输出（已脱敏）
├── scripts/
│   ├── alc287-amp.sh              # 写功放 COEF
│   ├── install-alc287-amp.sh      # 装成 LaunchAgent（每 2 秒重写）
│   ├── hidpi/
│   │   ├── DisplayProductID-1301.plist
│   │   └── install-hidpi-override.sh
│   ├── rotate/
│   │   ├── mode.sh                # 4 档分辨率切换
│   │   ├── reset-display.sh       # 黑屏时盲操作救回
│   │   └── install-rotate-tools.sh
│   └── power/
│       └── battery-watch.sh       # 判定“插着电却在掉电”（只信 mAh 走势）
└── tools/
    ├── alc-verb                   # AppleALC 寄存器读写
    └── displayplacer              # v1.4.0（Intel）
```

## 五、快速开始（5 步）

1. **换三码**：`EFI/OC/config.plist` 里的 `SystemSerialNumber / MLB / SystemUUID / ROM`
   已替换为占位值，`SystemProductName` 保持 `MacBookPro16,3`。
   用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) 生成自己的，**不要抄别人的三码**。
2. **写 U 盘 / 写 ESP**：`EFI/` 整个目录放进 EFI 分区（FAT32）。
3. **BIOS**：关 Secure Boot、关 **Always On USB**、NVMe=AHCi、关 Fast Boot。
4. **首次进系统后跑一次外放补丁**：
   ```bash
   sudo bash scripts/install-alc287-amp.sh
   ```
   （不跑这一步，耳机有声、外放没声，见 `docs/05`）
5. **想要字大且锐利**：
   ```bash
   sudo bash scripts/hidpi/install-hidpi-override.sh
   ~/Library/Scripts/rotate/mode.sh 1
   ```

完整流程照 **`docs/12-复刻检查清单.md`** 打勾即可。

## 六、六个最容易卡住的点（本仓库的核心价值）

### 1. 外放没声音 ≠ 驱动没装好

ALC287 的扬声器功放**不在标准 pin/verb 体系里**，挂在 vendor 节点 `0x20` 的
**COEF 间接寄存器**上，默认关闭；而且**每次音频流重建（换歌/切 App/唤醒）都会被复位**。
表现为：耳机有声、蓝牙有声，扬声器设备在但完全没声；`0x17` pin 已使能、DAC 在推流。
解法：`alc-verb` 写一组 COEF，并用 LaunchAgent **常驻重写**（每 2 秒，CPU 占用 0%）。
→ `docs/05-声卡与外放.md`

### 2. 三星 PM991a 会 75 秒写超时 + kalloc panic，且会掉 PCIe 链路

原厂 PM991a 被 macOS NVMe 驱动误判，必须用 `PC711ProbeForce`（`IOProbeScore=100000`）
抢在 `AppleNVMe` 之前接管，并 `SetApfsTrimTimeout=0`。否则：抹盘卡死、安装到一半 panic。

更麻烦的是**链路掉线**：合盖睡觉醒 panic、关机后冷启动要试好几次，
panic 里 `CSTS=0xffffffff / VID=0xffff` 说明设备已从总线消失——这条**配置层无解**。
Dortania 把 PM981/PM991 明确列为 NOT supported，根治只能换 2242 盘。
→ `docs/06-三星PM991a.md`（第 8–11 节含证据与换盘清单）

### 3. 触屏一开，键盘就死 = VoodooInput 重复注入

`VoodooI2C` 与 `VoodooPS2Controller` 各内嵌一份 `VoodooInput`，同时加载会互相打架。
正确做法：**只保留一份独立 VoodooInput**，`VoodooI2CHID` 排在 PS2 四件套之后，
不要加 `-vi2c-force-polling`。
→ `docs/03-触屏与输入.md`

### 4. 内屏没有缩放档 & 旋转"半即时"

macOS 不认识这块定制面板，只给原生死分辨率；需要自己写 **EDID override**
（`DisplayVendorID-e6f/DisplayProductID-1301.plist`）才有 HiDPI 档。
1080×675（背板恰好等于原生 2160×1350）会被核显拒绝，实测最稳的是 **960×600 HiDPI**。
旋转：`0→90` 命令不报成功、画面也不动，**重启后才以竖屏起来**；`90→0` 即时。
无加速度计驱动 → 自动旋转做不到。
→ `docs/09-显示-HiDPI与旋转.md`

### 5. Wi-Fi 能用 ≠ 有隔空投送（而且这台机器换不了博通卡）

itlwm 走的是 `IOEthernet` 而不是 `IO80211`：上网没问题，但**系统 Wi-Fi 面板显示"关闭"、必须用 HeliPort**，
且没有 AWDL → 隔空投送 / 接力 / 个人热点都不可用。
想"换张博通卡解决"在这台机器上**行不通**：AX201 是 CNVio2 通道，博通卡走 PCIe，协议与针脚都不兼容，插上不认。
现实路线：换 `AirportItlwm` 社区版（可回退）、或干脆用 **USB-C 转 RJ45（RTL8156B 免驱）** 当稳定网络。
→ `docs/14-WiFi替代方案.md`

### 6. Type-C 是真的能出画面，别买错转接头

左侧两个全功能口支持 DP Alt Mode（规格 4K@60Hz），核显 framebuffer 里已经暴露两个 DP connector（port 5/6）；
右侧那个口只传数据，永远出不了画面。转接设备必须写"支持 DP Alt Mode"，DisplayLink 方案不算。
→ `docs/13-外接显示与TypeC视频输出.md`

## 七、版本清单

| 组件 | 版本 |
|---|---|
| macOS | 15.8.5 (24H350)，Darwin 24.6.0 |
| OpenCore | 1.0.x（`LauncherOption=Full`） |
| Lilu | 1.7.3 |
| VirtualSMC / SMCBatteryManager / SMCProcessor / SMCSuperIO | 1.3.9 |
| WhateverGreen | 1.7.2 |
| AppleALC | 1.9.8（`layout-id 11`） |
| VoodooI2C 2.9.1 / VoodooI2CHID 1.0 / VoodooInput 1.1.7 | — |
| VoodooPS2Controller | 2.3.8 |
| itlwm | 2.3.0（+ HeliPort） |
| IntelBluetoothFirmware / IntelBTPatcher | 2.5.0 |
| BlueToolFixup | 2.7.3 |
| NVMeFix | 1.1.4 |
| PC711ProbeForce | 1.8.2（自制） |
| displayplacer | 1.4.0（Intel） |

boot-args：`-v debug=0x100 keepsyms=1 -igfxblt alcverbs=1`
（`alcverbs=1` 是外放补丁的前提，**不可去掉**；稳定后可去掉 `-v`）

## 八、验证与遗留

- 已逐项实测并留了命令输出的：显示/显卡、亮度、触屏、键盘、触摸板、Wi-Fi、蓝牙、
  耳机、外放、电池、充电、NVMe、HiDPI、**USB-C 视频输出（能出画面）**。
- **已知受限（非配置可解）**：原装 PM991a 掉 PCIe 链路 → 冷启动需重试、合盖睡觉醒 panic。
  详见 `docs/06` 第 8–11 节与 `evidence/12`、`evidence/13`；根治需换 2242 盘。
- **未验证**：拔 U 盘冷启动后的最终确认、关机 8 小时掉电复测、竖屏下触屏坐标、
  内置麦克风录音、外接屏分辨率/扩展模式/DP 音频、USB-C 转 RJ45 实测。
  详见 `docs/11-验证记录.md` 第 8 节。

## 九、免责声明

- 黑苹果是非官方安装方式，**不保证稳定与安全**，重要数据请自行备份。
- 仓库内 kext 版权归原作者（Lilu/AppleALC/VirtualSMC/WhateverGreen/NVMeFix 等为 BSD/GPL），
  本仓库只做**版本固定与归档**，请以官方 release 为准。
- config.plist 中三码已置空/替换，**请勿直接使用**，更不要拿去登录他人 iCloud。
- 文档与脚本采用 MIT 许可，见 `LICENSE`。
- 请勿用于二手翻新冒充正品 Mac 等场景。

## 十、致谢

- [Acidanthera](https://github.com/acidanthera)：OpenCore / Lilu / AppleALC / VirtualSMC / WhateverGreen / NVMeFix / VoodooPS2
- [OpenIntelWireless](https://github.com/OpenIntelWireless)：itlwm / HeliPort / IntelBluetoothFirmware
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C)：触屏与 GPIO
- [jakehilborn/displayplacer](https://github.com/jakehilborn/displayplacer)：分辨率与旋转命令行
- deepin 社区 & 远景论坛同机型帖：ALC287 功放 COEF 的线索