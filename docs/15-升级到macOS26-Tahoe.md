# 15 · 从 macOS 15.8.5 升级到 macOS 26 Tahoe（26.7.5 / 25G450）

> 本机实测：**同一台 YOGA Duet IML 2020（82E9）上，15.8.5 与 26.7.5 两套系统并存**，
> 26 已进桌面并可用（无线、外放、触屏、触摸板、键盘全部工作），见 `docs/16`（双系统）与 `docs/21`（EFI 变更清单）。
>
> 本文只写"装机过程中真正卡住的三件事"和最终参数，不重复 `docs/02` 的通用安装流程。

---

## 一、结果先看

| 项目 | 15.8.5（原有） | 26.7.5（新增） |
|---|---|---|
| 卷 | `mac`（`mac - 数据`） | `Tahoe`（`Tahoe - Data`），APFS **配额 256 GB** |
| Darwin | 24.6.0 | **25.6.0** |
| 机型伪装 | MacBookPro16,3 | **MacBookPro16,1**（`Mac-E1008331FDC96864`） |
| 无线 | itlwm 2.3.0 + HeliPort | **ForbiddenItlwm 0.8.0-alpha.2（原生 Wi-Fi 接口）**，见 `docs/18` |
| 外放 | AppleALC（layout 11）+ COEF 守护 | **SimpleHDA + AppleALC 协作**，见 `docs/19` |
| 触屏 / 触摸板 / 磁吸键盘 | ✅ | ✅（VoodooI2C 2.9.1 + VoodooPS2 2.3.8） |
| 拔键盘不再 panic | 本来就不需要 | **需要 IOHIDFamily 补丁**，见 `docs/17` |

Tahoe 卷的容量是"配额"而不是"独立分区"，实测：

```
Capacity Quota: 256000000000 B (256.0 GB)      # Tahoe - Data
Capacity Consumed: 15575040000 B (15.6 GB)     # 6.1% reached
```

> 从 80 GB 扩到 256 GB 是改 `Tahoe - Data` 的 quota（`diskutil apfs resizeVolume` 加 quota 语义），
> 不是重新分区，**不影响 15.8.5 卷，也不需要抹盘**。

---

## 二、卡点 1：安装器说"此计算机不兼容"

用 26 安装器（`安装 macOS Tahoe`）双击后直接弹"**此计算机与 macOS 不兼容**"，连抹盘界面都进不去。

**原因**：`MacBookPro16,3` 不在 Tahoe 的支持机型表里（Tahoe 最低到 2018 年 MacBook Pro，`16,1` 在列，`16,3` 是 2019 末 13"，被排除）。

**处理**：把 SMBIOS 伪装改成 **`MacBookPro16,1`**，`BoardProduct = Mac-E1008331FDC96864`，
`SystemSerialNumber / MLB / SystemUUID / ROM` 沿用原来的（不换三码，避免动 iCloud 授权）：

| 字段 | 15.8.5 | 26 Tahoe |
|---|---|---|
| SystemProductName | MacBookPro16,3 | **MacBookPro16,1** |
| BoardProduct | Mac-E7203C0F68AA0004 | **Mac-E1008331FDC96864** |
| 三码（SN/MLB/UUID/ROM） | 沿用 | **沿用同一套** |

> 结论：**16,1 也能正常跑 15.8.5**（Sequoia 支持到 16,4），所以合并成一套配置时统一用 16,1 即可，
> 不必为两个系统留两套 SMBIOS —— 这也是 `docs/16` 合并方案能成立的前提。

---

## 三、卡点 2：安装器"已损坏"

改完机型后能进安装流程，但一到准备阶段就报 **"安装 macOS 时发生错误 / 安装器已损坏，需要重新下载"**。

**真因不是下载坏了**，而是 `InstallAssistant.pkg` 解包出来的
`SharedSupport.dmg` **必须是带 UDIF footer 的 pkgdmg**，用来给安装器做内容校验；
手工解包/改写过的 dmg 缺少这段 footer，安装器校验直接判"损坏"。

**处理**：把 `SharedSupport.dmg` 以**硬链接**方式重建为合法 pkgdmg（保留原 inode 与 footer，
不重新打包、不重新压缩），安装器即通过校验。要点：

- 不要用"重新 `hdiutil create`"的方式再造一个 dmg —— 那会把 footer/压缩块换掉，校验反而更难过；
- 安装器缓存（`/macOS Install Data`）里如果已经写进坏 dmg 的哈希，需要先删掉这个目录再重跑安装器。

---

## 四、卡点 3：装完进桌面后"无线没了、外放没了"

这两条不是安装问题，是 **Tahoe 下旧驱动失效**：

- `itlwm 2.3.0` 在 26 上加载了但不出接口，`HeliPort` 也连不上 → 换 `ForbiddenItlwm 0.8.0-alpha.2`，见 `docs/18`；
- `AppleALC` 单独用只能出耳机、不出外放 → 与 `SimpleHDA 1.0.4` 协作 + 按需写 COEF，见 `docs/19`；
- 额外收获：26 下第一次拔磁吸键盘直接 panic（`IOHIDDevice::didTerminate` page fault）→ 见 `docs/17`。

---

## 五、这次升级做对了什么（可复制的顺序）

1. **先备份 15.8.5 的 EFI**（U 盘上留一份完整 `EFI/` 目录 + tar.gz），任何一步失败都能回退；
2. **改机型 → 再抹盘**：机型不改，安装器根本不给你抹盘的机会；
3. **Tahoe 先只给 80 GB**，装完确认能进系统、能上网、能出声，再 `resizeVolume` 加 quota 到 256 GB；
4. **驱动分域**：老 kext 与 26 专用 kext 用 `MinKernel / MaxKernel` 圈开，一次 EFI 带两套系统（`docs/16`）；
5. 每改一次 `config.plist` 都 `plutil -lint`，并在 U 盘留 `config.plist.bak-<时间>`。

> 反例（本机踩过）：先抹盘再改机型 —— 安装器拒装，盘已经空了，只能从头再来。
