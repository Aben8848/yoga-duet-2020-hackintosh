# 19 · Tahoe 26 的外放：SimpleHDA 1.0.4 + AppleALC 1.9.8 协作 + 按需写 COEF

> 15.8.5 用的"AppleALC 1.9.8 + `alcverbs=1` + 每 2 秒无条件写 COEF"那套，在 26 上**只出耳机、不出外放**。
> 本文记录 26 上的解法，以及把它改成"只在真的播放时才写"的功耗优化。

---

## 一、现象

- 音量滑块在动、`system_profiler SPAudioDataType` 里设备在、`Current SampleRate 48000`；
- **耳机插上立刻有声，拔掉耳机、内置扬声器完全没声**；
- 15.8.5 的 `local.alc287amp` 守护照常跑，但 `alc-verb` 写进去的 COEF 像是被谁重置了。

`ALC287` 的扬声器功放**不在标准 pin/verb 体系**里，挂在 vendor 节点 `0x20` 的 COEF 间接寄存器上，
默认关闭，而且**每次音频流重建（换 App / 唤醒 / 切输出）都会被复位** —— 这条与 15.8.5 相同（`docs/05`）。
26 上不同的是：**光有 AppleALC 的 pin 路由，功放根本不会被使能**（`alcverbs=1` 也救不回来）。

---

## 二、解法：让 SimpleHDA 负责"把功放叫醒"，AppleALC 负责路由

| 组件 | 版本 | 职责 |
|---|---|---|
| `AppleALC.kext` | 1.9.8 | 声卡布局与 pin 路由（耳机 / 扬声器切换） |
| `SimpleHDA.kext` | **1.0.4**（`cn.laobamac.SimpleHDA`） | 26 上补上功放使能这一步，让内置扬声器真的出流 |
| `alc-verb` + LaunchAgent | 自维护 | 音频流重建后**重写 COEF**，把功放重新打开 |

DeviceProperties 里的音频键（本机现役）：

| 键 | 值 |
|---|---|
| `layout-id` | `7` |
| `alc-layout-id` | `11` |

> 两个 layout 值并存不是笔误：`layout-id` 给系统挑设备拓扑，`alc-layout-id` 给 AppleALC 挑配置，
> 26 上这一对组合才既有耳机自动切换、又有外放。

kext 加载顺序（本机现役）：`SimpleHDA` 紧跟 `AppleALC` 之后。
若装好后仍然只有耳机有声，可以试把 `SimpleHDA` 提到 `AppleALC` **之前**再验证一次。

---

## 三、COEF 写什么（和 15.8.5 同一套值）

`amp.sh` 通过 `~/Library/Scripts/alc287amp/alc-verb` 对 vendor 节点 `0x20` 写两段序列：

```
左: 0x500 0x24 / 0x4b0 0x41 / 0x500 0x26 / 0x4b0 0x02 / 0x4b0 0x00 / 0x4b0 0x00 / 0x4b0 0x20
右: 0x500 0x24 / 0x4b0 0x46 / 0x500 0x26 / 0x4b0 0x0c / 0x4b0 0x00 / 0x4b0 0x2a / 0x4b0 0x20
```

判断"到底有没有写进去"：`alc-verb 0x20 0x500 0x24` 读响应，
以及播放状态下看音量、听感（本机右侧比左侧略轻是正常，序列里 `0x46` 与 `0x0c` 不同）。

---

## 四、功耗优化：从"每 2 秒无条件跑"改成"只在播放时写"

原来的守护是 `StartInterval 2` + 每次无条件 15 条 `alc-verb`。实测代价：

| 状态 | 单次 CPU 时间 | 折算 |
|---|---|---|
| 改造前（无条件） | **0.128 s** | 每小时 ≈ 230 s CPU ≈ 常占 5% 一个核，且每 2 秒把 CPU 从空闲唤醒 |
| 改造后（空闲直接退出） | **0.02 s** | 几乎可忽略 |
| 改造后（正在播放） | 0.13 s | 与原来一致，该写的还是写了 |

判断"是否在播放"不用轮询声卡，读一条断言就够：

```bash
pmset -g assertions | grep -q "context.preventuseridlesleep"
```

`coreaudiod` 只要在输出音频就会持有 `preventuseridlesleep`；空闲时没有这条断言 → 直接 `exit 0`。
登录时用 `--force` 无条件写一次，避免"刚开机没声音要手动点一下"。

脚本与安装器：`scripts/alc287-amp.sh`、`scripts/install-alc287-amp.sh`
（`StartInterval 2`、`RunAtLoad true`、`ProgramArguments = amp.sh --force`，标签用中性的 `local.alc287amp`）。

---

## 五、验收

| 检查 | 期望 |
|---|---|
| `system_profiler SPAudioDataType` | 默认输出 `内建输出`，`Output Source: 内置扬声器`，48 kHz / 2ch |
| 拔耳机 | **外放有声**（不是"设备在但静音"） |
| 播放一段音乐后暂停 30 秒再播 | 第一声就有（说明流重建后 COEF 被补回） |
| `launchctl list \| grep alc287` | 退出码 `0` |
| 空闲时 `ps` 观察 | 守护只在播放期间占 CPU |

---

## 六、边界与回退

- `SimpleHDA` 是 26 专用（`MinKernel 25.0.0`），15.8.5 上不加载，两系统互不影响；
- 26 后续小版本若改了 HDA 层，`SimpleHDA` 可能失效（表现为又只剩耳机），此时优先查有没有新版；
- 回退：`SimpleHDA` 改 `Enabled=false` → 回到"只有耳机"，但至少系统还能用；
- **不要**为了外放去装 `VoodooHDA`：本机在 15.8.5 装过（`config-V-外放版VoodooHDA`），
  与 AppleALC 抢设备、麦克风与耳机切换都会坏，属于已知的坏路。
