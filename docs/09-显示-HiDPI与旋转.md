# 09 · 显示：HiDPI 缩放、横竖屏旋转

> 本章解决三件事：①原生 2160×1350 下字太小；②系统不给"缩放"档位；③能不能把屏转 90°。
> 结论先说：**HiDPI 用 EDID override 打开了（960×600 最稳）**；
> **旋转能转，但内屏"0 → 90°"必须重启才生效**；**自动旋转做不到（无重力传感器驱动）**。

---

## 1. 面板基线

| 项 | 值 |
|---|---|
| 面板 | 13" CSOT，`LEN8290`，**2160×1350**，16:10 |
| EDID vendor | `0x0e6f`（十进制 3695，目录名 `DisplayVendorID-e6f`） |
| EDID product | `0x1301`（十进制 4865，文件名 `DisplayProductID-1301`） |
| 原生 PPI | 约 200，100% 缩放时 UI 极小 |

## 2. 为什么系统不给缩放档

macOS 只对**它认识的**面板提供"更多空间/更大文字"那几档。
YOGA Duet 这块屏是联想定制型号，`/System/Library/Displays/Contents/Resources/Overrides` 里没有对应条目，
于是「显示器 → 分辨率」只给原生一档，`displayplacer ... scaling:on` 也会被系统拒绝。

解法是**自己写一份 override**，告诉系统"这块屏支持这些 HiDPI 模式"。

### 2.1 override 文件（本仓库已附）

路径（root 所有，644）：

```
/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-e6f/DisplayProductID-1301.plist
```

内容要点：

```xml
<key>DisplayProductName</key><string>YOGA Duet 2020 Panel</string>
<key>scale-resolutions</key>
<array>
  <data>AAAIcAAABUYAAAAB</data>   <!-- 2160x1350，flag=1（HiDPI 基准） -->
</array>
```

`AAAIcAAABUYAAAAB` 是 16 字节的 base64，结构为：

```
u32 width | u32 height | u32 flags | u32 reserved
0x00000870 | 0x00000546 | 0x00000001 | 0x00000000
2160       | 1350       | HiDPI      | 0
```

生成方法（任意 Python 即可）：

```python
import struct, base64
d = struct.pack('>IIII', 2160, 1350, 1, 0)
print(base64.b64encode(d).decode())   # AAAIcAAABUYAAAAB
```

### 2.2 安装（本仓库脚本）

```bash
sudo bash scripts/hidpi/install-hidpi-override.sh
```

脚本做的事：建目录 → 拷 plist → `chown root:wheel` → `chmod 644`。
**写完不用重启**，`displayplacer list` 立刻能看到几十个 `scaling:on` 模式。

## 3. 实测：哪些档位能用

`displayplacer` 报错统一是 `Error finalizing mirroring, resolutions, and/or positions`，
意思是核显拒绝了这个"虚拟背板尺寸"。

| 目标（Looks like） | 背板（framebuffer） | 结果 |
|---|---|---|
| **960×600** | 1920×1200 | ✅ **可用、无黑边**（本机默认） |
| 1080×607 | 2160×1214 | ✅ 可用，上下各约 34px 黑边 |
| 720×450 | 1440×900 | ✅ |
| 840×525 / 800×600 / 800×500 / 960×540 | 对应对半 | ✅ |
| 1280×720 / 1280×800 | 2560×1440 / 2560×1600 | ✅（超采样，字更小更锐） |
| 1080×675 | 2160×1350 | ❌ `Error finalizing` |
| 1080×670 / 1080×660 / 1080×650 | 2160×1340/1320/1300 | ❌ |
| 1024×640 | 2048×1280 | ❌ |

**规律**：背板越接近原生 2160×1350 越容易被拒（尤其"恰好等于原生"的 2× 缩放）。
推测是 UHD 620 的显存/framebuffer 分配策略问题，未深究（可改 `framebuffer-stolenmem` 再试，
本机未做，因为 960×600 已经满足"字大且锐利"）。

> 想要"更大的信息量"就用 `mode.sh 2`（1080×607，代价是上下黑边）；
> 想要最锐利就用 `mode.sh 3`（原生 2160×1350，100% 缩放）。

### 3.1 本机日常状态（如实记录）

- 交付时的日常运行模式是 **1600×1000 / Scaling: off**（系统原生列表里就有的档，非 HiDPI）；
- 本仓库的 8 张截图与 `docs/11` 里的验证，是在 **960×600 HiDPI** 下拍的（这样字更大更锐、截图才有对比意义），
  拍完已切回 1600×1000；
- 两种模式都可用，按需切换即可：`mode.sh 1` ↔ `mode.sh 4`；
- 本机另外装了第三方显示管理工具 **BetterDisplay**（GUI 切分辨率/旋转更方便，但它带自己的守护进程，
  与本仓库脚本同时改分辨率时会互相覆盖，建议只用一个）。BetterDisplay 不在本仓库分发范围。

## 4. 切换脚本

```bash
~/Library/Scripts/rotate/mode.sh 1   # 960x600  HiDPI（默认，1920x1200 背板）
~/Library/Scripts/rotate/mode.sh 2   # 1080x607 HiDPI（2160x1214 背板，有黑边）
~/Library/Scripts/rotate/mode.sh 3   # 2160x1350 原生
~/Library/Scripts/rotate/mode.sh 4   # 1600x1000
```

脚本里的 `id:` 是 **Persistent screen id**（本机 `975590A5-804B-A164-6FBC-1932A5B09B18`）。
它在重装系统/换 EFI 后可能变化，用 `displayplacer list` 现查即可。

## 5. 旋转

### 5.1 命令

```bash
~/Library/Scripts/rotate/displayplacer "id:<id> degree:90"    # 竖屏
~/Library/Scripts/rotate/displayplacer "id:<id> degree:0"     # 横屏
```

### 5.2 实测行为（重要，容易误判）

| 操作 | 是否立即生效 | 说明 |
|---|---|---|
| `0 → 90` | ❌ 立即返回 `Unable to confirm ... rotated`，**桌面当场不变** | **重启后**才以 1350×2160 竖屏起来 |
| `90 → 0` | ✅ 立即生效 | 回到横屏 |

> 第一次测的时候因为"命令报错 + 画面没动"，误判成"不能旋转"；
> 结果下次开机屏幕是竖的，才确认是**延迟到重启生效**。这里留个记录，避免后人再踩。

### 5.3 自动旋转：做不到

```
I2C 总线上只有触屏 WACF2200（PNP0C50）
VoodooI2C 的 AccelerometerSensor / DeviceOrientationSensor / Sensor 实例数 = 0
```

即**没有重力/方向传感器驱动**，系统拿不到姿态，`随屏幕翻转自动转` 无实现基础。
平板模式下只能手动（脚本 / 菜单栏工具 / 快捷键）。

### 5.4 触屏坐标：未验证

旋转后触摸点是否跟着转，本机**没有实测**（竖屏要重启才生效，当时没做完整测试）。
VoodooI2CHID 也没有旋转矩阵配置项。若要长期竖屏使用，请自行验证：
竖屏下点左上角、右上角、正中，看落点是否偏移；偏移则需要额外的坐标映射工具。

## 6. 现成工具对比（不想自己写代码时）

| 工具 | 价格 | 内屏旋转 | 说明 |
|---|---|---|---|
| **displayplacer** | 免费（MIT） | 同上（需重启） | 命令行，本机已用；可包成脚本/快捷指令 |
| **BetterDisplay** | 免费版够用 | 官方文档称有 Screen Rotation 菜单（0/90/180/270），可设快捷键、可排除内置屏；**本机未实测内屏** | 有中文界面，`betterdisplaycli` 可脚本化 |
| **SwitchResX** | $16 | 老牌工具，Macworld 推荐用于"内屏转不了"的场景 | 功能最全，含自定义分辨率 |

> 结论：**旋转的物理限制来自"核显 + 内屏"，不在工具本身**。换任何 App，
> 内屏 `0→90` 都大概率仍要重启才生效；`90→0` 一般即时。

## 7. 风险与自救

旋转是这类机器**最容易把桌面搞到"看不见"的操作**（黑屏/超范围画面）。建议先备好：

1. **桌面放一个 `reset-display.sh`**，内容就一行：
   ```bash
   ~/Library/Scripts/rotate/displayplacer "id:975590A5-804B-A164-6FBC-1932A5B09B18 degree:0 res:960x600 color_depth:8 scaling:on"
   ```
2. **盲操作习惯**：Spotlight（⌘+空格）→ 输入 `reset-display` → 回车。
   画面错位时也能生效。
3. 极端情况：开机时进 Recovery / 或用另一台 Mac 挂载盘改 `~/Library/Preferences/ByHost/`
   里的显示配置，或直接拔盘重装显示配置。

## 8. 待办

- [ ] 竖屏下触屏坐标实测（偏差则需坐标映射）
- [ ] 试 `framebuffer-stolenmem=0x1A / fbmem=0x18` 后能否开 1080×675（真正 2× 全屏）
- [ ] BetterDisplay 在本机内屏上的实际表现