# 变更记录

本仓库记录**两台同型号实机**的适配过程：第一台从零跑通，第二台复用第一台的 EFI 与三码，
并补掉外放、显示、电源三块遗留问题。

---

## v2.3 — 2026-12-30（26 单系统：睡眠/合盖唤醒根治 + EFI 与 kext 清单入仓）

### 结论
- **"屏幕一黑就再也醒不了"不是驱动问题，是三星 PM991a 在 S3 恢复时掉 PCIe 链路。**
  `pmset -g log` 定格在 `Failure during wake: RP09(IONVMeController)`；
  panic 串 `nvme: "3rd party NVMe controller. PCI link down ... VID=0xffff DID=0xffff" @IONVMeController.cpp:5848`，
  崩溃线程 `IONVMeController::ThreadEntry`。`VID/DID=0xffff` 说明盘在 macOS 插手前就已不在总线上。
- **配置层救不回来**：`NVMeFix`、`pci-aspm-default=0`（RP09 与下游口都注入）、
  `hibernatemode 0/25`、关 dark wake、关 PowerNap、BIOS 关 ASPM/LTR —— 全部无效，
  与 acidanthera/bugtracker#2494 的结论一致（PM981/PM991 系列 S3 高风险）。
- **治本方向是"别用 S3"**：AOAC 机型（联想同族，OC-little 明文写过"采用 AOAC 技术的机器不具有 S3 睡眠功能"）
  把 DSDT 的 `_S3` 更名 `XS3`，再补 `SSDT-DeepIdle` 让 `IOPMDeepIdleSupported` 成立，
  系统睡眠落到 **S0 深度空闲（Deep Idle）**，NVMe 不掉链路。
- **实测**：合盖接电 169 s、空闲电池 475 s、合盖电池 387 s，三次全部 `Wake from Deep Idle`
  （唤醒 1～3 秒，合盖那次 `WakeTime 2.351 s`），**零 `Failure`、零新 panic**；改前同期唯一 panic 仍是 21:14:55 那次。
- **不再靠"关睡眠"凑合**：`SleepDisabled=0`，空闲睡眠恢复（接电 15 分钟 / 电池 5 分钟）。

### 变更
- 新增 `EFI-Tahoe-单系统-20261230/`：内建 ESP 实际在用的 26 单系统 EFI 脱敏副本 ——
  `BOOT/BOOTx64.efi`、`OC/OpenCore.efi`、`OC/config.plist`（含 `_S3→XS3` 补丁、`SSDT-DeepIdle`、`SysReport=false`）、
  12 个 SSDT、5 个 Driver、`OC/Kexts/清单.md`（27 个 kext 的 Bundle ID / 版本 / 分域 / 大小 / sha256 前 16）、
  `README.md`（三处差异、勿改清单、全文件 sha256、装回步骤、脱敏说明）。kext 二进制不入仓（约 58 MB），按清单自备。
- 新增 `docs/23-睡眠与唤醒-S3掉盘到DeepIdle.md`：症状、两段取证、为什么"配置层修不好"的对照表、
  路线 A（关睡眠，过渡）与路线 B（AOAC + Deep Idle，最终）的取舍、四步实施（含 iasl 从清华 Homebrew 镜像取的可行路径）、
  `pmset` 参数表、"看三行就知道成功还是失败"的判读法、实测表、已知边界（整夜未验、唤醒补丁不需要、双系统要补条件还原 SSDT）。
- 新增 `scripts/sleep/sleeplog.py` + `scripts/sleep/install-sleeplog.sh`：每 60 秒扫 `pmset -g log`，
  把 `Entering Sleep`/`Wake from`/`DarkWake from`/`Failure` 按"时间戳+类型+内容"去重后追加到
  `~/Library/Logs/sleeplog/睡眠记录.txt`。**注意不要写到 `~/Documents/`**：LaunchAgent 进程没有"文稿"目录的 TCC 授权，
  会 `Operation not permitted`（本机踩过）。
- 新增 `evidence/19-sleep-aoac-deepidle-20261230.txt`：改前 pmset 失败行 + panic 摘要、改动三处、
  改后 7 条完整睡眠/唤醒日志、`pmset -g custom` 快照。
- `README`：头部补一句现状；状态表"睡眠"从 ⚠️ 改为 **✅ Deep Idle 可用**（26 侧）；
  结构树加 `EFI-Tahoe-单系统-20261230/`、`docs/23`、`evidence/19`、`scripts/sleep/`；
  "最容易卡住的点"新增第 8 条（屏幕一黑再也醒不了 = 盘在 S3 恢复掉总线）；
  第八节"已知受限"改为"睡眠侧已在 26 绕开、15.8.5 未改"，并把"整夜掉电"列进 26 待做。
- `EFI/`（15.8.5）与 `EFI-双系统/` 保持归档，不再更新。

### 脱敏
- `EFI-Tahoe-单系统-20261230/OC/config.plist` 的 `PlatformInfo/Generic` 全部置占位值：
  `SystemSerialNumber = C02XXXXXXXXX`、`MLB = 00000000000000000`、
  `SystemUUID = 00000000-0000-0000-0000-000000000000`、`ROM = 00 00 00 00 00 00`；克隆后必须换成自己的。
- `evidence/19` 里 SSD 序列号写作"SN 已脱敏"；全文不含用户名、本机路径、硬件 UUID。
- 睡眠记录脚本用 `$HOME` / `os.path.expanduser`，安装器按当前用户生成 plist，不含任何固定路径。

### 边界
- 整夜（8 h+）睡眠与掉电速率未验证；`SSDT-LIDpatch-AOAC` 合盖唤醒补丁**没做也不需要**（本机开盖即醒）。
- 冷启动仍需重试（PM991a 冷启动写超时是另一条路径，未改动）。
- 双系统若要用这套方案，需补 `SSDT-NameS3-disable` / `SSDT-MethodS3-disable` 做非 Darwin 条件还原。

---

## v2.2 — 2026-12-27（把内建 ESP 实际在用的合并 EFI 收进仓库）

### 结论
- 仓库此前只有 `EFI/`（15.8.5 专用）和 `docs/21` 的**变更清单**，没有 26 那一侧的实物。
  这次把 1401 U 盘上、由部署脚本写进内建 ESP（`disk0s1`）的 `EFI_内建ESP_双系统_20261227` 收进仓库。
- 它一套 `config.plist` 同时引导 **15.8.5（kernel 24.x）** 与 **26.7.5（kernel 25.x）**：
  `itlwm` 用 `MaxKernel 24.99.99`、`ForbiddenItlwm` 用 `25.0.0–25.99.99`、`SimpleHDA` 用 `MinKernel 25.0.0`、
  `PC711ProbeForce` 用 `20.0.0–24.99.99`，IOHIDFamily 补丁只在 25.x 打。实测可用。
- 引导行为落实到配置里：`Timeout = 5`、`PickerMode External` + `OpenCanopy`、`PickerAttributes 17`。
  UEFI 阶段没有触摸屏驱动，拔了键盘就只能靠「5 秒超时 + `bless --setBoot` 定的默认项」兜住，
  或插 USB 鼠标在选单里点 —— 这一点写进了 `EFI-双系统/README.md` 第五节。

### 变更
- 新增 `EFI-双系统/`：`config.plist`（脱敏）、`BOOT/BOOTx64.efi`、`OC/OpenCore.efi`、
  `OC/ACPI/*.aml`（11 个 SSDT）、`OC/Drivers/*.efi`（5 个）、`OC/Kexts/清单.md`、`README.md`。
  共 20 个文件、约 1.9 MB 入仓。
- 新增 `EFI-双系统/OC/Kexts/清单.md`：27 个 kext 的 Bundle ID、版本、启用状态、
  `MinKernel/MaxKernel` 分域、体积、**整目录 sha256 前缀**、来源仓库。kexts 二进制不入仓（64 MB，
  且多为第三方产物），按清单自备；完整包放在本仓 Release 附件。
- 新增 `EFI-双系统/README.md`：分域原理表、缺什么怎么补、装回机器的五步、19 个文件的 sha256、引导行为。
- `README` 结构树加 `EFI-双系统/`，状态表后加一句「两套系统是同一份 EFI 引导的」指路。

### 脱敏
- `config.plist`：`SystemSerialNumber` / `MLB` / `SystemUUID` / `ROM` 全部换成占位值
  （`REPLACEWITHGENSMBIOS`、`REPLACEWITHGENSMBIOSMLB`、全 0 UUID、全 0 ROM），机型 `MacBookPro16,1` 保留。
- `itlwm.kext` 的 `Contents/Info.plist` 里硬编码的 SSID 抹成 `REPLACE_WITH_YOUR_SSID`（全树 2 处）。
- 全树复查（本机三码 / 硬件 UUID / 用户名 / 主机名 / 无线 SSID / 内网网段各一条模式）**无命中**。
  > 2026-12-30 补记：该行原先直接写出了被查的三码模式串，等于把要藏的东西写进审计记录，本次已改为描述性表述。

---

## v2.1 — 2026-12-27（更正：摄像头两路可用，纯 USB UVC 原生驱动）

### 结论
- **旧结论错了**：`README` 与 `docs/11` 把摄像头写成"Intel IPU4（`8086:8A13`），macOS 无驱动、OCLP 无解"。
  实测前、后两颗摄像头都是**标准 USB UVC 设备**，由 Apple 原生 `com.apple.UVCService` 驱动，
  **15.8.5 与 26.7.5 都能出图**，不需要任何第三方 kext，也不需要改 `config.plist`。
- 误判来源有两处：① 把 ACPI 里的 Intel IPU4 PCI 设备当成拍照路径（它只是 Windows 侧另一条链路）；
  ② USB 端口定制（`USBToolBox`/`UTBDefault`）没做全时摄像头**根本不枚举**，现象很像"没驱动"。
- 实测数据（26.7.5，见 `evidence/18`）：AVFoundation 枚举 **2 个设备**，
  前置 `Integrated Camera`（SunplusIT `1BAF:2CC6`，15 种格式）、后置 `Intergrated Rear Camera`
  （Realtek `0BDA:5603`，14 种格式），两者**最高 2592×1944@30fps**，都挂在内建 xHCI 的 USB2.0 High Speed 上。
- 两颗都注册为 `position = 0（unspecified）`，所以系统不会自动分前后：在 FaceTime / Photo Booth 的
  「摄像头」菜单里手动选，或按 `uniqueID` 区分（前置 `0x143000001bcf2cc6`、后置 `0x144000000bda5613`）。
- 边界：Windows Hello 红外/深度那套在 macOS 无对应栈（RGB 能出图，红外人脸解锁不可用）；
  摄像头自带麦克风未单独验证。

### 变更
- 新增 `docs/22-摄像头-UVC原生可用.md`：设备身份表、为什么以前会误判、三条自查命令、
  「打不开画面」按命中率排序的排查表（TCC 权限 / 被占用 / 端口裁剪 / 拔键盘后重排）、前后摄切换、边界。
- 新增 `scripts/camera-check.sh`：现场用 `swiftc` 编一个 Swift 小程序走 `AVCaptureDevice.DiscoverySession`
  枚举设备与格式（**只枚举不采集，不弹权限框**），再顺手 grep `UVCService`。
- 新增 `evidence/18-cameras-tahoe26.txt`：`system_profiler SPCameraDataType`、AVFoundation 枚举、
  USB 属性、驱动栈四段原始输出。
- `README` 状态表把"摄像头 / 读卡器 / 指纹"拆开：摄像头改 ✅（两系统），结构树与"已验证"清单同步。
- `docs/11-验证记录.md`：第 7 节"明确做不到"里摄像头行标注"已更正"，
  第 6 节"系统与服务"新增摄像头一行并附验证方式。

---

## v2.0 — 2026-12-27（macOS 26 Tahoe 装通 + 双系统 + 拔键盘 panic 根治）

### 结论
- **26 能在这台机器上跑**：26.7.5 (25G450 / Darwin 25.6.0) 已进桌面，无线、外放、触屏、触摸板、
  磁吸键盘全部可用，且与 15.8.5 并存（`Tahoe` 卷 APFS 配额 256 GB）。
- **26 安装器的两个"假故障"**：
  ① `MacBookPro16,3` 不在 Tahoe 支持列表 → 报"此计算机与 macOS 不兼容"（改 `MacBookPro16,1` 才给抹盘）；
  ② "安装器已损坏"真因是 `SharedSupport.dmg` 必须是带 **UDIF footer 的 pkgdmg**，用硬链接重建即过校验。
- **拔磁吸键盘必 panic 的根因找到并修掉**：`IOHIDDevice::didTerminate +0x1e`，
  `Kernel trap type 14`、`CR2=0x48`、`RAX=0` —— `_reserved` 已置空仍解引用 `[rax+0x48]`。
  在现役 `config.plist` 的 `Kernel→Patch` 加 **79 字节 Find/Replace**（`MinKernel 25.0.0 / MaxKernel 25.99.99`），
  语义为保留 prologue 后 `jmp` 到父类 `didTerminate` 入口、其余 NOP。补丁后连续拔装 3 次无 panic。
- **26 上旧驱动两处失效**：`itlwm 2.3.0 + HeliPort` 完全不出接口 → 换 **ForbiddenItlwm 0.8.0-alpha.2**，
  系统 Wi-Fi 面板直接可用、`en0` 是标准 `Wi-Fi` 端口、**HeliPort 可以删**；
  `AppleALC` 单独用只有耳机 → **SimpleHDA 1.0.4 协作** + 继续写 ALC287 功放 COEF（`layout-id 7` / `alc-layout-id 11`）。
- **双系统不用改固件菜单**：OC 不支持在选单里切 `config.plist`，标准做法是**一套合并配置**，
  kext 按 `MinKernel/MaxKernel` 分域（itlwm ≤24.99.99；ForbiddenItlwm/SimpleHDA ≥25.0.0），SMBIOS 统一 `16,1`。
  无键盘选系统：**触摸屏不可行**（I2C HID，UEFI 只看 `EfiSimplePointer`）、**USB 鼠标可行**、**5 秒超时 + bless 定默认**。
- **散热与电池**：macOS 侧**没有任何风扇/温度 SMC 键**（`F0Ac/F0Tg/FNum/TC0P…` 全空），
  Macs Fan Control / iStat 读取不到，风扇由 EC 自管；要"看见并控制"只能上 YogaSMC（`VPC2004`/`IDEA2004` 都在，前提满足）。
  电池 4707/5338 mAh = **88.2%**、137 循环、无永久故障。

### 变更
- 新增 `docs/15` 升级到 26 的三个卡点、`docs/16` 双系统、`docs/17` 拔键盘 panic 补丁（含完整十六进制）、
  `docs/18` 26 无线、`docs/19` 26 外放、`docs/20` 散热与电池、`docs/21` **EFI 变更清单（照着改即可复刻合并配置）**。
- 新增证据：`evidence/14`（26 实际加载的第三方 kext 与版本）、`evidence/15`（boot-args / 无线 / 音频 / 卷基线）、
  `evidence/16`（IOHID panic 原文与判读）、`evidence/17`（电池与散热基线）。
- 新增脚本：`scripts/check-hid-patch.sh`（校验补丁定位 + 回看 panic）、
  `scripts/power/thermal-battery-check.sh`（只读体检）、`scripts/power/battery-saving.sh`（省电，自带还原）、
  `scripts/power/enable-yogasmc.sh`（打开 YogaSMC 看风扇，自动备份）、
  `scripts/efi/deploy-dualboot-efi.sh`（写内建 ESP，备份 + 校验 + 回滚）。
- `scripts/alc287-amp.sh` 改为**按需执行**：没有音频输出直接退出（0.02s），播放时才写 COEF（0.13s）；
  原版每 2 秒无条件写 15 条（实测 0.128s/次 ≈ 常占 5% 一个核，且每 2 秒唤醒 CPU）。
  `scripts/install-alc287-amp.sh` 的 `ProgramArguments` 加 `--force`，保证登录时无条件写一次。
- `README` 改为一套配置对应两套系统的对照状态表、结构树与版本清单，新增第 3–7 条"最容易卡住的点"。

### 未做（如实记录）
- 26 的 `config.plist` / `ForbiddenItlwm.kext` / `SimpleHDA.kext` **尚未随仓库发布**（更新本文时这几个文件在 U 盘 EFI 里，
  且内建 ESP 未部署）；`docs/21` 已给出逐项变更清单，二进制到位后作为后续 commit 补进 `EFI-26/`。
- **合并配置写入内建 ESP 未执行**（挂载需 root 密码），脚本已备好；当前仍从 U 盘 EFI 启动。
- 省电项（`tcpkeepalive/proximitywake/ttyskeepawake/standbydelaylow/lowpowermode`）与 YogaSMC **均未启用**
  （按"不做更改"的要求停在这里），仅提供脚本与评估结论。
- 26 上尚未复刻：HiDPI EDID override、旋转、USB-C 视频输出复测、竖屏触屏坐标。

### 复测记录（2026-12-27）
- 26 冷启动进系统后：`en0` = `Wi-Fi`、`IO80211Interface` ×2、`Wi-Fi Power: On`；
  系统音频默认输出"内建输出 / Output Source: 内置扬声器 / 48 kHz / 2ch"。
- 拔装磁吸键盘 3 次：无新增 `Kernel-*.panic`。

---

## v1.6 — 2026-12-27（冷启动反复重启 / 睡眠唤醒 panic 定位：PM991a 掉 PCIe 链路）

### 结论
- **两个症状同一根因**：原装三星 PM991a 在冷启动和睡眠唤醒时都会把 PCIe 链路丢掉。
  panic 原文 `nvme: "3rd party NVMe controller. PCI link down ... CSTS=0xffffffff VID=0xffff DID=0xffff"`
  @ `IONVMeController.cpp:5713`，说明设备已从总线上消失，不是超时、不是 TRIM、不是队列深度。
- **不是 OpenCore 的问题**：12-27 那次开机共上电 6 次，6 份 OC 日志**全部**走到
  `AAPL: #[EB|LOG:EXITBS:START]`（均已成功交棒 `boot.efi`），失败发生在 macOS 内核阶段；
  `last reboot` 只记录到最后成功那次，前 5 次连 wtmp 都没写进去。
- **排除电量**：反复重启期间 `Using AC (Charge: 87 → 91%)`，一直插电且在充电。
- **权威依据**：Dortania Anti-Hackintosh Buyers Guide 把 Samsung PM981/PM991 列为 **NOT supported**，
  并写明"即便用 NVMeFix 修过，仍有大量 kernel panic"；中文资料同样点名 `MZALQ512HALU` 必须避开。
  → 配置层无解，**换 2242 盘是唯一根治手段**。

### 变更
- `docs/06` 新增第 8–11 节：链路掉线现象、已排除的猜测表、已做的缓解（含边界）、
  结论与权威依据、**M.2 2242 换盘清单**（含 970 EVO Plus 只有 2280 装不进等坑）；
  第 6 节换盘建议表同步修正。
- `docs/07` 新增第 8 节：`PowerTimeoutKernelPanic=false` 与 `standby/autopoweroff/powernap=0`
  为什么这么改、怎么复核，以及"别误解成睡眠已可用"的现状说明。
- `README` 状态表新增"冷启动（关机后再开）"行，睡眠行标为**受限**并注明根因；
  "最容易卡住的六个点"第 2 条扩写为超时 + 链路掉线两件事；验证与遗留区分"已知受限 / 未验证"。
- 新增证据：`evidence/12-nvme-link-down-panic.txt`（panic 原文与判读）、
  `evidence/13-coldboot-retry-logs.txt`（当天 6 次上电的 OC 交棒时间表）。

### 复测记录（2026-12-27）
- 冷启动 6 次上电 → 第 6 次进系统；间隔 22→47 秒，越试越易过，与"冷态链路训练不稳定"吻合。
- 合盖睡觉醒仍会黑屏无反应（12-26 19:14 panic 同一处）。

---

## v1.5 — 2026-12-26（充电异常闭环）

### 结论
- 拔掉 USB-C 扩展坞、适配器直插**左侧口**后复测：3 分钟 **+94 mAh**、电压 8.33→8.37 V（约 18 W 入电池），
  真实充电。此前"插着电却在掉电"的主因是**扩展坞的 PD 直通功率不足**，与 SMC/EC 补丁无关。
- 纠正上一版的一个误判字段：`ChargerData/ChargingCurrent` 在本机**充电时也读 0**，不能当判据；
  可靠判据是 **mAh 走势 + 电池电压区间**（放电 7.91–8.10 V / 充电 8.33–8.37 V）。

### 文档
- `docs/07` 第 7.3 节改写（误判字段澄清 + 双判据表），新增 7.6 节"实测结论（问题闭环）"与处置建议。
- `docs/11` 充电一栏由 ⚠️ 改回 ✅，并注明"经坞会只维持不充电"。
- `evidence/11-charging-anomaly.txt` 补处置后复测原始输出。

---

## v1.4 — 2026-12-26（充电异常判定）

### 新增
- `scripts/power/battery-watch.sh`：按电池实际容量（mAh）走势判定"是否真的在充电"，
  不采信 `IsCharging` 与 `Amperage` 符号（本机符号与 Apple 约定相反，放电时也为正）。
- `docs/07` 第 7 节：AC 已连接却掉电的实测案例（9 分钟净掉 87 mAh）、
  `ChargerData ChargingCurrent = 0` 的判据、6 类原因与 3 步排查顺序。
- `evidence/11-charging-anomaly.txt`：本次现象的命令原始输出。

### 修正
- `docs/07` 第 5 节电池容量改为实测值（`MaxCapacity 4700 / DesignCapacity 5338`，≈88%）。

---

## v1.3 — 2026-12-26（隐私复查 + 外接显示 + Wi-Fi 替代方案）

### 新增
- `docs/13-外接显示与TypeC视频输出.md`：左侧两个全功能 USB-C 支持 DP Alt Mode（规格 4K@60Hz）的
  硬件依据、核显 framebuffer 暴露两个 DP connector（port 5/6）的实测证据、转接设备选型、
  外屏不亮的 6 步排查顺序。
- `docs/14-WiFi替代方案.md`：itlwm 的能力边界（无 `IO80211` / 无 AWDL）、
  7 种替代路线对比表（保持现状 / AirportItlwm 社区版 / 换博通卡 / USB Wi-Fi / USB-C 转 RJ45 /
  手机共享 / 随身 Wi-Fi），含 SIP 代价与本机可行性判定。
- `evidence/10-connectors.txt`：connector 类型与当前显示模式的原始输出。

### 修正
- **换博通卡在本机不可行**：AX201 为 CNVio2（`_SB.PCI0.CNVI`），博通卡走 PCIe（`RP0X.PXSX`），
  协议与针脚均不兼容，插上不识别；已在 `docs/14` 写明，避免复刻者白买卡。
- `docs/11` 与 README 的「USB-C 视频输出」由 ❓ 未测改为 ✅ 可出画面，
  并把"分辨率/扩展模式/DP 音频"单独列为未逐项记录项。
- README "容易卡住的点" 由 4 条扩为 6 条（补 Wi-Fi/AWDL 与 Type-C 两条）。
- README 状态表补「USB-C 视频输出 ✅」「有线网 ⚠️」，HiDPI 说明改为"起用 960×600、可回 1600×1000"。

### 隐私
- 8 张截图重新处理：系统设置截图裁掉整个侧边栏（含 Apple ID 名称与头像），
  蓝牙页额外模糊「此 Mac 可被发现为 …」整行，终端截图为重新拍摄并裁掉标题栏（不再出现用户名/主机名），
  电源页改为带行首锚点的 `ioreg` 抓取（不再带出电池 `Serial`）。
- 全仓文本复查：`docs/`、`evidence/`、`scripts/` 中无真实序列号、MLB、UUID、ROM、IP、用户名、主机名；
  `config.plist` 三码为占位值。`docs/04` 中出现的 `192.168.x.x` 仅为示例写法。

---

## v1.2 — 2026-12-26（第二台收尾 + 技术存档）

### 新增
- `docs/09-显示-HiDPI与旋转.md`：EDID override 原理、全部可用/不可用档位实测表、
  `0→90` 需重启才生效的结论、无加速度计驱动的证据。
- `docs/10-性能与功耗.md`：CPU/内存/磁盘/电池实测数据与 `pmset` 现状。
- `docs/11-验证记录.md`：逐项功能实测状态（含"未验证"清单）。
- `docs/12-复刻检查清单.md`：从零复刻的 10 阶段打勾清单。
- `scripts/hidpi/`：内屏 HiDPI override 与安装脚本。
- `scripts/rotate/`：4 档分辨率切换、黑屏盲操作救回、工具安装脚本。
- `tools/displayplacer`（v1.4.0 Intel）。
- `evidence/`：命令原始输出（已脱敏）。
- `screenshots/`：8 张本机实拍（显示 / 声音 / 蓝牙 / 触控板 + 4 张终端证据）。

### 修复
- **外放（第二次修）**：确认「音频流重建会把 ALC287 的功放 COEF 复位」，
  改为 LaunchAgent 每 2 秒重写（`RunAtLoad`），开机自启。
- **关机掉电**：`FixShutdown` 缺失（补 `true`）+ BIOS `Always On USB` 仍供电；
  `pmset` 调整为 `hibernatemode 0 / powernap 0 / womp 0`（已生效）。
- **显示**：重新确认 HiDPI override 生效（`Resolution 960x600 / Scaling on`，
  `UI Looks like 960x600`）。

### 已知问题
- 1080×675 HiDPI（背板恰好 2160×1350）被核显拒绝，最稳为 960×600。
- 内屏 `degree:90` 不即时生效，必须重启。
- 竖屏下触屏坐标未验证。

---

## v1.1 — 2026-12-25（第二台进入系统）

### 新增
- 第二台（同型号、三星硬盘、BIOS ERCN24WW）用第一台交接包引导成功。
- `docs/05-声卡与外放.md`：ALC287 COEF 补丁首次落地（手工写入即时有声）。
- `docs/07-电源与关机掉电.md`：用 `pmset -g log` 的 `Sleep/Wakes since boot: 0`
  证明"真关机仍在耗电"，定位到 `FixShutdown` 与 `Always On USB`。
- `docs/02-安装与引导.md` 第 3~4 节：EFI 落到内置 ESP 的完整命令与坑
  （脏卷需 `fsck_msdos`；`bless` 在 SIP enabled 下报 `0xe00002e2`）。

### 修复
- 触屏 + 键盘同时失效：去掉重复注入的 `VoodooInput`，只保留独立一份。
- 三星 PM991a 抹盘卡死 / 安装中 panic：`PC711ProbeForce`（`IOProbeScore=100000`）
  抢注 + `SetApfsTrimTimeout=0`。

---

## v1.0 — 2026-12-21 ~ 12-24（第一台从零安装）

### 新增
- U 盘安装 macOS 15 Sequoia，OpenCore 引导，SMBIOS `MacBookPro16,3`。
- `docs/01-硬件与BIOS.md`：机型、PCI 路径、DeviceProperties、BIOS 必改项。
- `docs/03-触屏与输入.md`、`docs/04-无线与蓝牙.md`、`docs/06-三星PM991a.md`。
- `docs/08-故障排查.md`：按现象反查的排障表。
- `scripts/alc287-amp.sh`、`tools/alc-verb`。
- 第一台导出 `EFI/`（25 个 kext、5 个 ACPI、5 个 UEFI 驱动）。

### 清理
- EFI 内删除未启用 kext：`AppleALC66`、`AppleALC.kext.bak-裁剪版`、
  `PC711Probe.kext`（非 Force 版）、`VoodooHDA.kext`。
- 删除数十份 `config.plist.bak-*` 历史副本与 `._*` AppleDouble 文件。

### 备注
- 第一台原厂 SN 会触发 DEP 组织注册拦截（Error -44,006），改用生成三码后正常。
- 第一台 BIOS 为 ERCN20WW，第二台 ERCN24WW，配置通用。