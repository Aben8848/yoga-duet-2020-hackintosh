# 01 · 硬件基线与 BIOS 设置

## 1. 机器身份

| 项 | 值 |
|---|---|
| 型号 | Lenovo YOGA Duet IML 2020 |
| 机型代码 | **82E9** |
| 主板 | LENOVO LNVNB161216 |
| BIOS | 第二台 ERCN24WW（第一台 ERCN20WW）；两版均可正常引导 |
| EC | ITE 系列，需 SSDT-EC / SSDT-EC-USBX |

> 同代 Comet Lake-U + ALC287 的机型（Yoga Slim 7 14IIL05、IdeaPad 5 等）
> 大量配置可复用，但 `layout-id`、触屏 I2C 路径、PM991a 补丁需要按机器核对。

## 2. 部件与 PCI 路径

```
CPU        i5-10210U (Comet Lake-U, 4C8T)
iGPU       PciRoot(0x0)/Pci(0x2,0x0)     8086:9B41  → spoof 0x3e9b（UHD 630 驱动）
HDEF       PciRoot(0x0)/Pci(0x1F,0x3)    10EC:0287  → layout-id 11
XHCI       PciRoot(0x0)/Pci(0x14,0x0)    8086:02ED
WiFi/BT    PciRoot(0x0)/Pci(0x14,0x3)    8086:02F0 / 8087:0026
NVMe       PciRoot(0x0)/Pci(0x1D,0x0)    144D:A809  (Samsung PM991a)
I2C0       PciRoot(0x0)/Pci(0x15,0x0)    8086:2E8   → 触屏 WACF2200
GPI0       PciRoot(0x0)/Pci(0x15,0x1)    INT34BB
```

## 3. DeviceProperties 实际配置

```
PciRoot(0x0)/Pci(0x2,0x0)
  AAPL,ig-platform-id  03009B3E   (data)
  device-id            9B3E0000   (data)

PciRoot(0x0)/Pci(0x1F,0x3)
  layout-id            0B000000   (data, = 11)
```

> 说明：`layout-id` 用 **data**（4 字节小端）而非 number，避免个别 OpenCore 版本解析差异。
> 11 是 ALC287 通用 layout；21 对应 Yoga Slim 7-14IIL05（本机 `0x14` 节点未接，会没声）；
> 13 对应 Legion 5 Pro（本机会导致扬声器设备消失）。

## 4. BIOS 必改项

| 项目 | 设置 | 原因 |
|---|---|---|
| Secure Boot | **Disabled** | OpenCore 未签名 |
| Always On USB / USB 充电 | **Disabled** | 关机后仍给 USB 供电，是"关机掉电"的元凶之一 |
| SATA / NVMe 模式 | AHCI | macOS 不支持 RAID/RST |
| Fast Boot | Disabled | 避免跳过 USB 初始化 |
| VT-d | Disabled（或保留 + 在 OC 里开 `DisableIoMapper`） | 本仓库用后者 |
| CFG Lock | 若可解锁则解锁；不能则 `AppleCpuPmCfgLock=true` | 电源管理 |
| Boot Order | 把 `OpenCore` 排第一 | 免 U 盘启动 |

## 5. ACPI 文件（EFI/OC/ACPI，共 11 个）

| 文件 | 作用 | 必需 |
|---|---|---|
| SSDT-PLUG.aml | 注入 `plugin-type=1`，启用 XCPM | 是 |
| SSDT-EC.aml | 伪造 EC（配合 USBX 让电池/充电正常） | 是 |
| SSDT-USBX.aml | USB 供电属性（充电电流正确） | 是 |
| SSDT-PNLF.aml | 背光设备 `PNLF`，亮度调节依赖 | 是 |
| SSDT-GPI0.aml | GPIO 控制器，触屏依赖 | 是 |
| SSDT-XOSI.aml | 把 `_OSI` 应答成 Windows，唤醒部分 ACPI 分支 | 是 |
| SSDT-RTCAWAC.aml | 关闭 AWAC，强制用 RTC | 建议 |
| SSDT-SBUS.aml | 补 `SBUS` 节点 | 建议 |
| SSDT-MCHC.aml | 补 `MCHC`，避免设备树缺节点 | 建议 |
| SSDT-ALS0.aml | 伪造环境光传感器（部分机型亮度自动调节依赖） | 可选 |
| SSDT-USB-Reset.aml | USB 端口复位（解决唤醒后 USB 掉设备） | 可选 |

> ACPI 里 11 个文件与 `config.plist → ACPI/Add` 一一对应，**新增/删除 aml 时两边都要改**。

## 6. 已知无法适配的部件

- **摄像头**：Intel IPU4（`8086:8A13`）无 macOS 驱动，OpenCore Legacy Patcher 亦无解。
- **读卡器**：Realtek `1217:8621` 无驱动。
- **指纹**：硬件为独立安全芯片，不支持。
- **重力/霍尔传感器**：无驱动，平板模式自动旋屏不可用（可用第三方工具手动旋转）。