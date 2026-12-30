# 内建 ESP 实际在用的 EFI · macOS 26 Tahoe 单系统（2026-12-30）

这是本机（YOGA Duet IML 2020 / 82E9）内建硬盘 `disk0s1` 上一份**实机运行、逐项验收过**的
OpenCore EFI 的脱敏副本。系统为 **macOS 26.7.5（25G450 / Darwin 25.6.0）单系统**，
不再同时引导 15.8.5。

与仓库里另外两份的历史关系：

| 目录 | 是什么 | 状态 |
|---|---|---|
| `EFI/` | 15.8.5 专用 EFI（2026-12-26 收档） | 归档，仅当你要装 15.8.5 |
| `EFI-双系统/` | 一套 config 引导 15.8.5 + 26 | 归档，仅当你要双系统 |
| **`EFI-Tahoe-单系统-20261230/`** | **本目录**：26 单系统 + AOAC 禁止 S3 + 电源空闲管理 | **当前推荐** |

> 本目录的 kext 二进制不入仓（合计约 58 MB），按 [`OC/Kexts/清单.md`](OC/Kexts/清单.md) 自备；
> 完整可引导包见本仓 Release 附件 `EFI-Tahoe-single-20261230.zip`。

---

## 一、相对旧 EFI 的差异（就三处，但都是关键）

### 1. ACPI/Patch 新增 `_S3 to XS3 (AOAC 禁止S3)`

```text
Comment:  _S3 to XS3 (AOAC 禁止S3)
Find:     5F 53 33 5F        ("_S3_")
Replace:  58 53 33 5F        ("XS3_")
TableSignature: DSDT          Count: 0     Enabled: true
```

本机（联想 AOAC 机型同族）在 S3 恢复时，三星 PM991a 会先掉 PCIe 链路（`CSTS=0xffffffff`、
`VID/DID=0xffff`），`IONVMeController::ThreadEntry` 随后 panic。把 DSDT 的 `_S3` 更名后，
macOS 侧查不到 S3 能力，不再走 S3 —— 这是绕开"盘掉总线"的**唯一安稳路径**。

### 2. ACPI/Add 新增 `SSDT-DeepIdle.aml`（94 字节）

```asl
DefinitionBlock ("", "SSDT", 2, "OCLT", "IDLE", 0)
{
    Scope (_SB)
    {
        Method (LPS0, 0, NotSerialized)
        {
            If (_OSI ("Darwin")) { Return (One) }
        }
    }

    Scope (_GPE)
    {
        Method (LXEN, 0, NotSerialized)
        {
            If (_OSI ("Darwin")) { Return (One) }
        }
    }
}
```

即：`_SB.LPS0` 与 `_GPE.LXEN` 在 `_OSI("Darwin")` 下返回 1。作用是把
`IOPMDeepIdleSupported` 置真、`IOPMSystemSleepType` 变 7 —— 系统睡眠改为
**S0 深度空闲（Deep Idle）**，不再进 S3。来源：OC-little《01-关于AOAC / 01-3-电源空闲管理》。

> 该 SSDT 用 `iasl` 编译时会报 2 条 "Not all control paths return a value" 警告，
> 属正常（非 Darwin 分支不返回），0 error。

### 3. `Misc/Debug/SysReport` 关闭

导出 ACPI 原始表只是做唤醒补丁时的取证手段，用完即关，避免每次开机往 ESP 写一份导出。

## 二、相对旧 EFI 不变的部分（勿动）

- `VoodooI2CHID` 的 `PlistPath = Contents/Info.plist`（写错触屏直接失效）
- HDEF 的 `layout-id` 必须是 **Integer 11**（写 String 或 7 会静音）
- `AAPL,ig-platform-id = 0900a53e`、`device-id = 9b3e0000`
- `SimpleHDA.kext` 与 `AppleALC.kext` **必须同时启用**：前者提供整颗 HDA 驱动，
  后者提供 `ALCUserClientProvider` 让 `alc-verb` 能给 ALC287 写 COEF（外放功放靠它）
- boot-args：`-v keepsyms=1 -igfxblt alcverbs=1 -ibtcompatbeta revpatch=sbvmm -alcbeta -itlawdloff itlwm_he=1 igfxagdc=0 -igfxcdc`

## 三、文件与 sha256（前 16 位）

| 文件 | sha256 | 字节 |
|---|---|---|
| `BOOT/BOOTx64.efi` | `c4c8e264ad0f59ea` | 53248 |
| `OC/OpenCore.efi` | `cd8e3c20c2748e82` | 872448 |
| `OC/config.plist` | `5df5c9f32bddbb2b` | 40064 |
| `OC/ACPI/SSDT-DeepIdle.aml` | `95039c58ebd7bb2e` | 94 |
| `OC/ACPI/SSDT-ALS0.aml` | `f4d0f299f1cda62c` | 132 |
| `OC/ACPI/SSDT-EC.aml` | `0a01f4489b67f472` | 303 |
| `OC/ACPI/SSDT-GPI0.aml` | `7c8ed909fd50af2f` | 142 |
| `OC/ACPI/SSDT-MCHC.aml` | `7c73d4031adbb029` | 105 |
| `OC/ACPI/SSDT-PLUG.aml` | `99cb5f0b3a003e6b` | 112 |
| `OC/ACPI/SSDT-PNLF.aml` | `ac5ad7891cf43e8e` | 141 |
| `OC/ACPI/SSDT-RTCAWAC.aml` | `81e48c3798698fcc` | 198 |
| `OC/ACPI/SSDT-SBUS.aml` | `c446f35d81bad46b` | 128 |
| `OC/ACPI/SSDT-USB-Reset.aml` | `3dd9b642c6ee0b68` | 110 |
| `OC/ACPI/SSDT-USBX.aml` | `8f037870fb3abc68` | 166 |
| `OC/ACPI/SSDT-XOSI.aml` | `01bf31e7c497265a` | 219 |
| `OC/Drivers/HfsPlus.efi` | `a55b5fff36578864` | 37892 |
| `OC/Drivers/OpenCanopy.efi` | `2f1e051b8339803e` | 151552 |
| `OC/Drivers/OpenRuntime.efi` | `12b9c3048bf4cd21` | 36864 |
| `OC/Drivers/ResetNvramEntry.efi` | `5217eff381595ecd` | 57344 |
| `OC/Drivers/apfs_aligned.efi` | `1663fa54103cf808` | 718340 |
| `OC/Kexts/清单.md` | `7206298a3ee56364` | 3929 |

## 四、装回机器

```bash
sudo diskutil mount disk0s1
# 1) 备份现有 EFI（务必先做）
sudo ditto /Volumes/EFI/EFI /path/to/回滚/EFI_$(date +%H%M)
# 2) 拷入
sudo rm -rf /Volumes/EFI/EFI/OC/ACPI/SSDT-DeepIdle.aml   # 若旧版已存在
sudo ditto "/path/to/EFI-Tahoe-单系统-20261230/BOOT/BOOTx64.efi" /Volumes/EFI/EFI/BOOT/BOOTx64.efi
sudo ditto "/path/to/EFI-Tahoe-单系统-20261230/OC/OpenCore.efi"  /Volumes/EFI/EFI/OC/OpenCore.efi
sudo ditto "/path/to/EFI-Tahoe-单系统-20261230/OC/config.plist"  /Volumes/EFI/EFI/OC/config.plist
sudo ditto "/path/to/EFI-Tahoe-单系统-20261230/OC/ACPI"          /Volumes/EFI/EFI/OC/ACPI
sudo ditto "/path/to/EFI-Tahoe-单系统-20261230/OC/Drivers"       /Volumes/EFI/EFI/OC/Drivers
# 3) 校验
plutil -lint /Volumes/EFI/EFI/OC/config.plist
```

kext 按 `OC/Kexts/清单.md` 逐个放回 `OC/Kexts/`，再在 config 里核对 `Kernel/Add` 共 27 项。

## 五、脱敏说明

- `PlatformInfo/Generic` 的三码已置占位值：
  `SystemSerialNumber = C02XXXXXXXXX`、`MLB = 00000000000000000`、
  `SystemUUID = 00000000-0000-0000-0000-000000000000`、`ROM = 00 00 00 00 00 00`。
  **必须换成你自己的**（`GenSMBIOS` 生成 MacBookPro16,1 三码；ROM 用你的网卡 MAC 六字节）。
  直接用占位值开机，iCloud/App Store 相关功能必然异常。
- 本目录内不含本机序列号、主板序列、硬件 UUID、SSD 序列号、用户名与个人路径。

## 六、验证到今天为止的结果

见 [`../../docs/23`](../../docs/23-睡眠与唤醒-S3掉盘到DeepIdle.md) 的实测表格：
合盖睡（接电 169 s）、空闲睡（电池 475 s）、合盖睡（电池 387 s）三次都是
`Wake from Deep Idle`，`WakeTime` 1–3 秒，无 `Failure during wake`、无新 panic。
