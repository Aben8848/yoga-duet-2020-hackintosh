# 22 · 摄像头：两路都是标准 USB UVC，macOS 原生可用（更正旧结论）

> **更正**：旧版 `README` / `docs/11` 把摄像头写成"Intel IPU4，macOS 无驱动、无解"——**这是错的**。
> 本机前后两颗摄像头都是**标准 USB UVC 设备**，走 Apple 原生 `com.apple.UVCService`，
> **不需要任何第三方 kext、不需要改 config.plist**，15.8.5 与 26 Tahoe 都能出图。

---

## 一、实测结论

| 项目 | 结果 |
|---|---|
| 设备数 | **2**（前置 + 后置），AVFoundation 与 `system_profiler` 都能枚举到 |
| 驱动 | Apple 原生 `com.apple.UVCService` + `IOUSBHostFamily`（EFI 里没有摄像头相关 kext） |
| 格式 | 前置 15 种、后置 14 种；**最高 2592×1944 @30fps** |
| 15.8.5 | ✅ 可用（用户实测） |
| 26.7.5 | ✅ 可用（本机实测，见 `evidence/18`） |

### 两颗摄像头的身份

| 摄像头 | USB 名 | VID | PID | 备注 |
|---|---|---|---|---|
| 前置 | `Integrated Camera`（USB 树里叫 `Integrated RGB Camera`） | `0x1BAF`（SunplusIT） | `0x2CC6` | 15 种格式 |
| 后置 | `Intergrated Rear Camera`（联想固件里就是这个拼写） | `0x0BDA`（Realtek） | `0x5603` | 14 种格式 |

两路都挂在内建 xHCI（`AppleUSBXHCISPT`）上，**USB 2.0 High Speed（480 Mbps）**，
所以不要指望 USB 3 的带宽 —— 2592×1944@30 已经是这两个模组的物理上限。

---

## 二、为什么以前会判成"无驱动"

1. **被 Intel IPU4 误导**：这台机器 ACPI/PCI 里确实有一台 `8086:8A13`（Intel Image Processing Unit 4），
   macOS 对它没有驱动。但**拍照不走 IPU4** —— 摄像头是 USB 设备，IPU 只是 Windows 侧的另一条处理链路。
   看到"IPU4 无驱动"就直接推断"摄像头不能用"，是当年的误判。
2. **USB 端口映射没做全时看不见**：本机用 `USBToolBox + UTBDefault` 做端口定制，
   如果内部端口被裁掉（`UsbConnector`/端口数不全），摄像头会**根本不枚举**，
   现象和"没驱动"一模一样。端口映射正确后它自己就出来了。

---

## 三、怎么自己确认（两条命令 + 一个小工具）

```bash
# 1. 系统层能不能看见
system_profiler SPCameraDataType

# 2. 驱动栈里有没有 UVC
kmutil showloaded --list-only | grep -i UVCService
#   → com.apple.UVCService (1) 在，就说明原生 UVC 生效

# 3. 应用层（AVFoundation）能不能枚举 + 支持哪些格式
bash scripts/camera-check.sh
```

`scripts/camera-check.sh` 会现场编译一个几行的 Swift 小程序（`swiftc` 来自 Command Line Tools），
用 `AVCaptureDevice.DiscoverySession` 列出设备名、uniqueID、格式数量与最高分辨率。
它**只枚举、不采集**，所以不会弹权限框、也不会占用摄像头。

本机输出（`evidence/18`）：

```
设备数：2
=== Intergrated Rear Camera   modelID: UVC Camera VendorID_3034 ProductID_22035   formats: 14   最高 2592x1944
=== Integrated Camera         modelID: UVC Camera VendorID_7119 ProductID_11462   formats: 15   最高 2592x1944
```

---

## 四、打不开画面时的排查顺序（按命中率排）

| # | 现象 | 原因 | 处理 |
|---|---|---|---|
| 1 | 设备能枚举，App 里黑屏/提示无权限 | **TCC 摄像头权限**没给 | 系统设置 → 隐私与安全性 → 摄像头，勾上该 App；首次调用会弹框，别点"不允许" |
| 2 | 只有某个 App 不行，别的可以 | 该 App 被别的进程占用，或它只认特定格式 | 关掉其它用摄像头的 App（含浏览器标签页）；换 Photo Booth / FaceTime 复测 |
| 3 | `system_profiler` 里**根本没有**摄像头 | USB 端口定制把它裁掉了，或内部 Hub 没枚举 | 检查 `USBToolBox`/`UTBDefault` 的端口 map，把两个摄像头所在端口标 `Internal` 并保留 |
| 4 | 拔插磁吸键盘后摄像头消失 | 键盘是 USB 复合设备，重新枚举时同一条 xHCI 上的设备会重排 | 等 3–5 秒；必要时 `sudo killall -9 AppleUSBHostController`（会断所有 USB）或重启 |
| 5 | 26 上升级小版本后没了 | 极少见（UVC 是系统自带栈），通常是 USB 端口策略变了 | 先按第 3 条查端口，不要急着加 kext |

> **不要**去找"摄像头 kext"：这台机器是标准 UVC，装第三方摄像头驱动只会和 `UVCService` 抢设备。

---

## 五、前后摄切换

两颗都注册为 `position = 0（unspecified）`，所以系统不会自动区分"前置/后置"：

- **FaceTime / Photo Booth**：菜单栏「摄像头」里手动选 `Integrated Camera`（前置）或 `Intergrated Rear Camera`（后置）；
- **命令行/自动化**：按 `uniqueID` 选设备（`0x143000001bcf2cc6` = 前置，`0x144000000bda5613` = 后置）；
- 想让它默认用前置：FaceTime 会记住上次选择，选一次即可。

---

## 六、边界（仍然做不到的）

- **Windows Hello 红外/深度**那一套在 macOS 里没有对应栈：可见光 RGB 能出图，红外人脸解锁不可用；
- 摄像头自带的**麦克风**没有单独验证（内置麦克风录音本来就是 `docs/11` 的遗留项），
  要确认就在「系统设置 → 声音 → 输入」里看有没有电平；
- 摄像头不参与 HiDPI / 旋转逻辑，`docs/09` 那套与它无关。

---

## 七、给复刻者的最小检查单

1. `system_profiler SPCameraDataType` 能列出 2 个设备；
2. `kmutil showloaded | grep UVCService` 有 `com.apple.UVCService`；
3. `bash scripts/camera-check.sh` 报 `设备数：2` 且最高分辨率 `2592x1944`；
4. Photo Booth 能出画面 —— 到这一步就不用再折腾了，**摄像头这块没有任何 EFI 配置项可调**。
