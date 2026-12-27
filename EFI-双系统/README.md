# EFI-双系统 —— 这台机器内建 ESP 里实际在用的那一套

这份取自 1401 U 盘上的 `EFI_内建ESP_双系统_20261227`——也就是 **2026-12-27** 由
`部署_双系统EFI到内建盘.command` 写进本机内建 ESP（`disk0s1`）的那一份，已脱敏。
它一套配置同时能引导 **macOS 15.8.5** 和 **macOS 26.7.5 Tahoe**。
（比对基准是 U 盘上的源目录；写进 ESP 的副本没有再用 root 回读逐字节核对，两者由同一次 `cp -R` 产生。）

> **先做这一步，否则开不了机**：`config.plist` 里的三码是占位值
> （`REPLACEWITHGENSMBIOS` / `REPLACEWITHGENSMBIOSMLB` / 全 0 UUID / 全 0 ROM），
> 必须用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) 或 OCAT 生成自己的，
> 机型固定选 **`MacBookPro16,1`**。两台机器共用同一套三码会互相顶号，iCloud/iMessage 会出问题。

---

## 一、为什么一个 config.plist 能带两套系统

OpenCore **不能在选单里切 `config.plist`**（一次启动只读一份）。所以 15.8.5 与 26 的驱动差异
全部靠 kext 的 `MinKernel` / `MaxKernel` 分域解决：

| 驱动 | 15.8.5（kernel 24.x） | 26.7.5（kernel 25.x） | 做法 |
|---|---|---|---|
| `itlwm.kext` 2.3.0 | ✅ 无线走它 | ❌ | `MaxKernel = 24.99.99` |
| `ForbiddenItlwm.kext` 0.8.0 | ❌ | ✅ 无线走它（系统 Wi-Fi 面板直接可用） | `MinKernel = 25.0.0`、`MaxKernel = 25.99.99` |
| `SimpleHDA.kext` 1.0.4 | ❌ | ✅ 外放必需（配合 AppleALC） | `MinKernel = 25.0.0` |
| `PC711ProbeForce.kext` | ✅ 三星 PM991a 探测 | ❌（26 由 Apple 原生 NVMe 接管） | `20.0.0 – 24.99.99` |
| `AppleALC.kext` | ✅ layout-id 7 | ✅ alc-layout-id 11 | 全内核生效 |
| `IOHIDFamily` 二进制补丁 | ❌ 不打 | ✅ 打（拔键盘 panic 根治） | `MinKernel 25.0.0 / MaxKernel 25.99.99` |

其余（Lilu、VirtualSMC 全家、WhateverGreen、VoodooI2C、VoodooPS2、蓝牙三件套、NVMeFix、
RestrictEvents、BrightnessKeys、XHCI-unsupported）两套系统共用，不分域。

`boot-args` 也是两侧兼容的一套：
`-v debug=0x100 keepsyms=1 -igfxblt alcverbs=1 -ibtcompatbeta revpatch=sbvmm -alcbeta -itlawdloff itlwm_he=1`

---

## 二、这份里有什么、没有什么

**已包含（全部脱敏后的原文）：**

```
EFI-双系统/
├── BOOT/BOOTx64.efi
├── config.plist              # 已改占位三码
└── OC/
    ├── OpenCore.efi
    ├── ACPI/*.aml            # 11 个 SSDT
    ├── Drivers/*.efi         # HfsPlus / OpenCanopy / OpenRuntime / ResetNvramEntry / apfs_aligned
    └── Kexts/清单.md         # 27 个 kext 的版本、分域、体积、sha256、来源
```

**没包含（体积 + 授权原因，按下面的清单自己放）：**

- `OC/Kexts/*.kext` 共 64 MB —— 全部是第三方二进制。版本号、`MinKernel/MaxKernel`、
  sha256、下载来源都在 [`OC/Kexts/清单.md`](OC/Kexts/清单.md) 里，照表放齐即可。
  其中 `SimpleHDA.kext`（国内社区产物，无公开仓库）和 `ForbiddenItlwm.kext` 比较难找，
  **完整 EFI 压缩包作为本仓库 Release 的附件提供**，直接下载即可。
- `OC/Resources/` 5.3 MB —— OpenCore 的图标/字体/语音资源，用官方 `OpenCore-RELEASE` 包里的原版即可。

---

## 三、装回一台机器上的顺序

1. **生成三码**（GenSMBIOS/OCAT，机型 `MacBookPro16,1`），填进 `config.plist` 的
   `PlatformInfo → Generic`：`SystemSerialNumber`、`MLB`、`SystemUUID`、`ROM`（ROM 填 6 字节网卡 MAC）。
2. 把 `OC/Kexts/清单.md` 里 27 个 kext 按名字放进 `OC/Kexts/`（`VoodooPS2Controller`、`VoodooI2C`
   的 `Contents/PlugIns/` 子 kext 用官方原样即可，`config.plist` 已按子路径登记）。
3. 从官方 `OpenCore-RELEASE 1.0.x` 取一份 `Resources/` 放进 `OC/`。
4. 整份复制到目标机的 ESP：`/Volumes/EFI/EFI/`（等于 `EFI/BOOT` + `EFI/OC`），
   或直接跑本仓库的 `scripts/efi/deploy-dualboot-efi.sh`。
5. 校验（可选但推荐）：把下面第四节表里的 sha256 对一遍。

---

## 四、文件校验（sha256）

| 文件 | 大小 | sha256 |
|---|---|---|
| `config.plist` | 39,108 B | `c927ed6a42c30903587379723b72dacead7528b51c8f62c1ee3a28ef571620fa` |
| `BOOT/BOOTx64.efi` | 53,248 B | `c4c8e264ad0f59ea9acd17f48457b1f30dd0b08439e5ac960dcc2043288236e2` |
| `OC/OpenCore.efi` | 872,448 B | `cd8e3c20c2748e8261a3ac78ab93f70b0508a4a02081ad951593fbc34c641e6e` |
| `OC/Drivers/HfsPlus.efi` | 37,892 B | `a55b5fff36578864ba6792c4c6369c71f6f35b61dd5a853ddf8583cd36c31d8f` |
| `OC/Drivers/OpenCanopy.efi` | 151,552 B | `2f1e051b8339803e4941daeea46a8e4033638e178ee971e56828519f6fba8503` |
| `OC/Drivers/OpenRuntime.efi` | 36,864 B | `12b9c3048bf4cd21133765bdc1355db513d7c60430347defcade1445e2a0b693` |
| `OC/Drivers/ResetNvramEntry.efi` | 57,344 B | `5217eff381595ecd1a642d735c4179870c69a72c1302cc38279e034d4bc0a95f` |
| `OC/Drivers/apfs_aligned.efi` | 718,340 B | `1663fa54103cf808b45fda3f0385626d1f1899a9ed8258d21a827db4426ed408` |
| `OC/ACPI/SSDT-ALS0.aml` | 132 B | `f4d0f299f1cda62cf5bcf0433c18bf4ab8186ae81bc64cb62703ac47da0b66ac` |
| `OC/ACPI/SSDT-EC.aml` | 303 B | `0a01f4489b67f472beadae33630e86906bb9d5a74fb7dbdb39b059b011d0a232` |
| `OC/ACPI/SSDT-GPI0.aml` | 142 B | `7c8ed909fd50af2ff589767a2cdfc74e58c73177de91aa79737fd836bd06c170` |
| `OC/ACPI/SSDT-MCHC.aml` | 105 B | `7c73d4031adbb029149099299f16732f576ce44e0508aba0136487519fc16348` |
| `OC/ACPI/SSDT-PLUG.aml` | 112 B | `99cb5f0b3a003e6ba933044c5ab5c9f535d2a6cd199ae0398c26174d57aa78d7` |
| `OC/ACPI/SSDT-PNLF.aml` | 141 B | `ac5ad7891cf43e8e7ce29d8ec94b2a32939c3e91f2d3041ed356d137d984d891` |
| `OC/ACPI/SSDT-RTCAWAC.aml` | 198 B | `81e48c3798698fccb9d565073d12740c6e84731fe6307ad89ce95d1e3d20eebb` |
| `OC/ACPI/SSDT-SBUS.aml` | 128 B | `c446f35d81bad46b0afb312f473036ca6f2cbdeaf51e7f824bb331bb2ccf8f35` |
| `OC/ACPI/SSDT-USB-Reset.aml` | 110 B | `3dd9b642c6ee0b687bcead92e9898a4f3dcd4f2f19c52afdf4cc976a87cc87bc` |
| `OC/ACPI/SSDT-USBX.aml` | 166 B | `8f037870fb3abc68b9ac6491dedf82e2a882f81210a94e2f391d26caddcbceea` |
| `OC/ACPI/SSDT-XOSI.aml` | 219 B | `01bf31e7c497265aeb4354ee9eb0c3ca60ac1a59b21b65f66663b8ae6bac6b93` |

`config.plist` 的 sha256 会因为你自己填三码而变化，属正常；其余文件应当完全一致。

---

## 五、引导行为（实测）

- **选单**：`PickerMode = External` + `OpenCanopy`，图形界面，`PickerAttributes = 17`（含 `UsePickerHints`）。
- **超时**：`Timeout = 5`，5 秒不操作自动进**默认项**；默认项由最后一次 `bless --setBoot` 决定，
  不是按字母序。想固定默认系统就 `sudo bless --mount /Volumes/<卷> --setBoot`。
- **UEFI 阶段没有触摸屏**：触摸屏驱动是内核态的 VoodooI2C，OpenCore 选单里用不了。
  拔了磁吸键盘就没法选系统 —— 所以要「拔键盘也能开机」，必须让 **5 秒超时 + 正确的默认项**兜住，
  或者插一个 USB 鼠标（OpenCanopy 支持鼠标点击）。
- **不要用它去启动非本机型的系统**：机型伪装是 `MacBookPro16,1`，混用别的机器会掉 iCloud。

---

## 六、和仓库其它部分的关系

- 逐条变更来源：`docs/21-EFI变更清单-15.8到26.md`
- 双系统机制与选单取舍：`docs/16-双系统引导-15.8与26共存.md`
- 拔键盘 panic 补丁的十六进制与验证方法：`docs/17-拔键盘panic-IOHIDFamily补丁.md`
- 仓库根目录 `EFI/` 是 **15.8.5 专用**的完整二进制（含 kexts），与本目录用途不同：
  `EFI/` 能直接启动 15.8.5，`EFI-双系统/` 是两套系统共用、但需要自己补 kexts。
