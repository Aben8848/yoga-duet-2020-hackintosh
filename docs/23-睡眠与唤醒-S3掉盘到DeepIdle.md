# 23 · 睡眠与唤醒：从「S3 掉盘 panic」到「AOAC + Deep Idle」

> 适用：YOGA Duet IML 2020（82E9）+ 三星 PM991a（`MZALQ512HALU-000L2`）+ macOS 26.7.5（25G450）
> 结论：**不要试图修 PM991a 的 S3 掉盘，也不要关睡眠凑合；把机器改成不支持 S3，只走 S0 深度空闲。**
> 状态：已实测通过（合盖 / 空闲两种入口，接电 / 电池两种电源，共 4 次，无 panic）。

---

## 一、症状

- 屏幕关闭或合盖后过一段时间，**开盖/按键完全无反应，只能长按电源键**。
- 偶尔能醒，但醒来 1～3 秒内黑屏重启（`-v` 下就是内核 panic 屏）。
- 现象与系统版本无关，15.8.5 与 26 都有，只是概率不同。

## 二、取证

### 1. pmset 日志给出失败点

```text
2026-12-30 21:14:55  Sleep    Entering Sleep state due to '': Using AC (Charge:0%)
2026-12-30 21:14:55  Failure  Failure during wake: RP09(IONVMeController) : Some drivers failed to handle setPowerState panic
```

`RP09` 就是 PM991a 挂的那条 PCIe 根端口。失败点不在 USB、不在 EC、不在显卡，**在 NVMe**。

### 2. panic 报告确认根因

`/Library/Logs/DiagnosticReports/Kernel-2026-12-30-211451.panic`：

```text
panic(cpu 4 caller ...): nvme: "3rd party NVMe controller. PCI link down.
Delete IO submission queue. fBuiltIn=1 MODEL=SAMSUNG MZALQ512HALU-000L2 FW=AL2QFXV7
CSTS=0xffffffff US[1]=0x0 US[0]=0x109 VID=0xffff DID=0xffff CRITICAL_WARNING=0x0."
@IONVMeController.cpp:5848
Panicked task ... pid 0: kernel_task
com.apple.iokit.IONVMeFamily : __ZN16IONVMeController11ThreadEntryEv + 0x135
```

`VID=0xffff / DID=0xffff / CSTS=0xffffffff` 的意思是：**盘在总线上已经不存在了**。
崩溃线程是 `IONVMeController::ThreadEntry` —— 系统醒来后它去读提交队列，读到一片 0xFF 就 panic。

### 3. 为什么"配置层修不好"

acidanthera/bugtracker#2494 的同类案例已把能试的都试了：

| 手段 | 结果 |
|---|---|
| `NVMeFix.kext` | 无效（本机一直装着） |
| `pci-aspm-default=0` 注入（RP09 与下游口） | 无效（本机一直注入着） |
| `hibernatemode 0 / 25` | 无效 |
| 关 dark wake / 关 PowerNap | 无效 |
| BIOS 关 ASPM / 关 LTR | 无效 |
| 醒来后等 5 秒做 Secondary Bus Reset | 无效，读回来还是 `0xFFFF` |

共性结论：**盘在 macOS 插手之前就已经掉链路**，属于 PM981/PM991 系列在 S3 恢复路径上的固件级问题，
没有软件补丁能把它救回来（这一点与 `docs/06` 的记录一致）。

### 4. AOAC 机型的旁证

OC-little《01-关于AOAC》原文：

> 采用 AOAC 技术的机器不具有 S3 睡眠功能（如 Lenovo PRO13），一旦进入 S3 就会睡眠失败，
> 表现就是无法唤醒、呈死机状态。

本机是同族联想 AOAC 机型，症状逐字对上。**方向不是"修 S3"，而是"让 macOS 别用 S3"。**

---

## 三、两条路，以及为什么选 B

### 路线 A（临时）：干脆不进系统睡眠

```bash
sudo pmset -a sleep 0 disablesleep 1 standby 0 autopoweroff 0 \
              powernap 0 womp 0 tcpkeepalive 0 proximitywake 0 hibernatemode 0
sudo pmset -c displaysleep 10
sudo pmset -b displaysleep 5
```

- 优点：5 分钟就能见效，零风险，`SleepDisabled=1` 一眼可查。
- 缺点：合盖也不睡，放包里持续耗电发热；只是"不崩"，不是"能睡"。
- 这套曾是过渡方案，本仓库早期版本里就是它。

### 路线 B（最终）：禁止 S3 + 启用 S0 深度空闲

AOAC 机型本就不该有 S3。把 `_S3` 从 DSDT 里"改名藏掉"，再补两个方法让
`IOPMDeepIdleSupported` 成立，睡眠就变成 **S0 深度空闲（Deep Idle）**：
CPU/大部分设备降入低功耗，**NVMe 不掉链路**，唤醒 1～3 秒。

代价：Deep Idle 是"深一点的空闲"，不是"断电保存现场"，所以：

- 长时间（几天）不充电仍会掉电，但不会丢数据（APFS 一致）；
- 合盖不放包里也行，但**别指望放一个月还有电**；
- `standby`/`hibernatemode` 依旧保持关闭（它们会把机器往 S4/hibernate 推，那是另一条坑）。

---

## 四、实施（三步，全部在 ESP 内完成）

### 0) 先备份

```bash
sudo diskutil mount disk0s1
sudo ditto /Volumes/EFI/EFI ~/Documents/回滚/EFI_$(date +%m%d-%H%M)
cd ~/Documents/回滚 && tar czf EFI_$(date +%m%d-%H%M).tar.gz EFI_$(date +%m%d-%H%M)
```

回滚就是把整棵 `EFI` 拷回去，或单独把 `config.plist` 换成备份那份。

### 1) 禁 S3：`_S3` → `XS3`

`config.plist` → `ACPI/Patch` 追加：

```text
Comment         : _S3 to XS3 (AOAC 禁止S3)
Find            : 5F 53 33 5F
Replace         : 58 53 33 5F
TableSignature  : DSDT
OemTableId      : （留空）
Count           : 0
Enabled         : true
```

原理：macOS 判断"本机支不支持 S3"靠的是 DSDT 里的 `_S3`（`_S3` 包了 `_PRW`、
`SLP_TYP` 等对象）。把名字改掉，系统就认为本机没有 S3，`IOPMSystemSleepType`
不会再落到 3，也就不会去走那条会掉盘的恢复路径。

> 注意：OC-little 还给了 `SSDT-NameS3-disable` / `SSDT-MethodS3-disable` 两个"条件还原"补丁
> （非 Darwin 时把 `_S3` 还回去，避免影响 Windows/Linux）。本机是**单系统**，直接改名即可；
> 若你要双系统，请加上对应的 SSDT。

### 2) 启 Deep Idle：`SSDT-DeepIdle.aml`

源码（OC-little《01-3-电源空闲管理》原样）：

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

放进 `OC/ACPI/SSDT-DeepIdle.aml`，并在 `ACPI/Add` 追加一条 `Enabled=true`。
本机编译出的 aml 只有 **94 字节**，sha256 前 16 位 `95039c58ebd7bb2e`。

**没有 iasl 怎么编译？** 本文档实测可行的一条路：从清华 Homebrew 镜像取 x86_64 瓶子
（Homebrew 新版已不再提供 x86_64 darwin 的 `brew install acpica`）：

```bash
curl -L -o /tmp/acpica.tgz \
  https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/acpica-20260408.sonoma.bottle.tar.gz
mkdir -p /tmp/acpica && tar xzf /tmp/acpica.tgz -C /tmp/acpica
find /tmp/acpica -name iasl -type f        # 取出来直接用，能在 Tahoe 上跑
/tmp/acpica/.../iasl -p SSDT-DeepIdle SSDT-DeepIdle.dsl
```

（GitHub codeload 直下 ACPICA 源码在这台机器上会被截断在 ~4 MB，`gzip -t` 失败，别浪费时间。）

### 3) 关掉取证开关

`Misc/Debug/SysReport` 改回 `false`。它只在你要做唤醒补丁、需要 DSDT 原文时才开。

### 4) 电源策略（用户态，不需要动 EFI）

```bash
sudo pmset -c sleep 15           # 接电空闲 15 分钟进 Deep Idle
sudo pmset -b sleep 5            # 电池空闲 5 分钟进 Deep Idle
sudo pmset -a disablesleep 0 standby 0 autopoweroff 0 powernap 0 \
              womp 0 tcpkeepalive 0 proximitywake 0 hibernatemode 0 lidwake 1 \
              disksleep 0
```

| 项 | 接电 | 电池 | 说明 |
|---|---|---|---|
| `sleep` | 15 | 5 | 空闲多久进 Deep Idle |
| `displaysleep` | 10 | 5 | 屏幕先睡 |
| `disksleep` | 0 | 0 | 盘永不休眠，避免"盘停了叫不醒" |
| `standby` / `autopoweroff` | 0 | 0 | 不许滑向 S4 |
| `hibernatemode` | 0 | 0 | 不写休眠镜像 |
| `powernap` / `womp` / `tcpkeepalive` / `proximitywake` | 0 | 0 | 关掉一切定时"闹醒"，减少唤醒次数 |
| `lidwake` | 1 | 1 | 开盖即醒 |
| `SleepDisabled` | 0 | — | 关键：要清掉，否则根本不进睡 |

> `pmset` 会警告 "Disk sleep should be non-zero whenever system sleep is non-zero"。
> `disksleep 0` 的意思是"盘不主动休眠"，与警告所指的"盘睡死叫不醒"是两回事，可以忽略。

---

## 五、验证（学会看这三行就够）

```bash
pmset -g log | grep -E "Entering Sleep|Wake from|Failure|DarkWake from" | tail -12
```

- **成功**：`Entering Sleep state due to 'Clamshell Sleep' / 'Idle Sleep'` 之后，
  下一行是 `Wake from Deep Idle [CDNVA] : due to ...`，没有 `Failure` 行。
- **失败**：出现 `Failure during wake: RP09(IONVMeController)`，或
  `/Library/Logs/DiagnosticReports/` 多出新的 `Kernel-*.panic`。
- **还在走 S3**：`Wake from Normal Sleep` / `Entering Sleep state due to ''` —— 说明
  `_S3` 改名没生效（检查 `TableSignature` 是否写成 `DSDT`、`Find` 是否 5 字节、补丁是否 Enabled）。

本机实测（2026-12-30）：

| 时刻 | 入口 | 电源 | 结果 |
|---|---|---|---|
| 22:19:33 → 22:22:22 | 合盖（169 s） | 接电 | `Wake from Deep Idle`，`WakeTime 2.351 s` |
| 22:51:42 → 22:59:37 | 空闲（475 s） | 电池 | `Wake from Deep Idle`，`due to XDCI/UserActivity Assertion` |
| 23:02:22 → 23:08:49 | 合盖（387 s） | 电池 | `Wake from Deep Idle`，`due to XDCI/HID Activity` |
| 23:0x → 23:xx | 键盘/触屏唤起 | 电池 | 正常，无 `Failure` |

同期唯一 panic 仍是 21:14:55 那次（改前的 S3 崩溃），改后**零新增**。

## 六、还没做的事 / 已知边界

1. **整夜（8 h+）未验证**。Deep Idle 长时间的表现、掉电速率待观察。建议先合盖过夜跑一次。
2. **唤醒补丁没做，也不需要**。OC-little 的 `SSDT-LIDpatch-AOAC` + `SSDT-FnQ-AOACWake`
   是给"合盖后开盖不醒、必须按键才醒"的机器用的；本机开盖即醒（日志里
   `AppleACPILid` 的 `eventType:3` 一到就 `Wake from Deep Idle`），所以不加，避免多一层变量。
   若你换到别的 AOAC 机型出现"开盖不醒"，再去核对 EC/LID 路径（联想命名未必是 `H_EC.LID0`）。
3. **双系统场景要补条件还原 SSDT**（见四.1 的注意）。
4. **文件保险箱/固件密码**与睡眠无关，未验证组合。
5. **每天记录睡眠事件**：用 `scripts/sleep/` 里的小工具，见下节。

## 七、配套：睡眠记录

`scripts/sleep/install-sleeplog.sh` 会装一个每 60 秒扫一次 `pmset -g log` 的 LaunchAgent，
把 `Entering Sleep` / `Wake from` / `DarkWake from` / `Failure` 追加到
`~/Library/Logs/sleeplog/睡眠记录.txt`（按"时间戳+类型+内容"去重，不会重复写）。

```bash
bash scripts/sleep/install-sleeplog.sh
tail -6 ~/Library/Logs/sleeplog/睡眠记录.txt
```

出问题的时候不用再翻系统日志、翻控制台，直接看这个文件就知道哪一次醒得不对。
（注意：LaunchAgent 里的进程没有"文稿"目录的 TCC 授权，所以日志落在 `~/Library/Logs/`，
不要改回 `~/Documents/`，否则会 `Operation not permitted`。）
