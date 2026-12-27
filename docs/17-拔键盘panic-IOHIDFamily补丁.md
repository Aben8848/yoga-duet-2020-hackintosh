# 17 · 拔掉磁吸键盘就 panic：IOHIDDevice::didTerminate 空指针（Tahoe 26 专用补丁）

> ★ 这是 26 上唯一一个**新增的、必须打的**内核补丁。15.8.5 不需要（25.x 的内核函数体不同）。
>
> 症状：Tahoe 26 下**拆掉磁吸键盘（Pogo Pin → USB 复合设备）**、或键盘被移除的瞬间，
> 整机立刻卡死重启，没有"正在关机"，也没有保存任何东西。

---

## 一、panic 原文（本机三次实测中的两次，同签名）

```
panic(cpu 2 caller 0xffffff80116d5cca): Kernel trap at 0xffffff8013802640, type = 14=page fault, registers:
CR0: 0x000000008001003b, CR2: 0x0000000000000048, CR3: 0x0000000029c64000, CR4: 0x00000000003626e0
RAX: 0x0000000000000000, ...
Fault CR2: 0x0000000000000048, Error code: 0x0000000000000000, Fault CPU: 0x2, PL: 0, VF: 1
0xffffffdd22b50ce0 : 0xffffff8013802640 com.apple.iokit.IOHIDFamily : __ZN11IOHIDDevice12didTerminateEP9IOServicejPb + 0x1e
0xffffffdd22b50e90 : 0xffffff8011c9a1e9 mach_kernel : __ZN9IOService15terminateWorkerEj + 0x659
Kernel Extensions in backtrace:
   com.apple.iokit.IOHIDFamily(2.0)[9CBB876B-58F7-3705-908C-413FC636FF9F]@0xffffff80137f4000->0xffffff801386efff
System shutdown begun: NO
```

另一次（18:48:59）RIP 换成 `0xffffff8009202640`，其余寄存器、CR2、调用栈、kext 版本**完全一致**。
（同一天 18:26:45 那次是另一回事：`nvme: "3rd party NVMe controller. PCI link down"`，属 `docs/06` 的 PM991a 老问题，别混。）

---

## 二、根因

`IOHIDDevice::didTerminate(IOService*, uint32_t, bool*)` 在**设备被移除**时清理内部状态，
它从 `this->_reserved` 取 `eventSource`：

```
RDI = 0xffffff99c5ddcd80        ; this 指针
RAX = 0                        ; _reserved = NULL
[RDI+0xC8] -> 0x0              ; 取 _reserved
[RDI+0xC8] -> RAX = 0
mov rdi, [rax+0x48]            ; ← CR2 = 0x48，读 0x0+0x48
```

也就是**拆卸时序下 `_reserved` 已被释放/置空，而 `didTerminate` 仍然去解引用它**。
`0x1e` 处的指令字节确认为 `48 8b 78 48`（`mov rdi, [rax+0x48]`），与 CR2=0x48 一一对应。

触发设备：`Duet 7 USB Composite Device`（HAILUCK CO.,LTD，磁吸键盘的 USB 复合描述符），
拔键盘时 USB HID 复合设备整树被 terminate，正好撞上这个时序。

---

## 三、补丁（79 字节 Find / Replace）

`Kernel → Patch` 新增一条，字段：

| 字段 | 值 |
|---|---|
| Identifier | `com.apple.iokit.IOHIDFamily` |
| Comment | `Bypass IOHIDDevice::didTerminate _reserved UAF (Tahoe 26, CR2=0x48) - detach-keyboard panic fix` |
| Base | *(空)* |
| BaseSkip | `0` |
| Count | `1` |
| Enabled | `true` |
| Limit | `0` |
| Skip | `0` |
| MinKernel | `25.0.0` |
| MaxKernel | `25.99.99` |
| Arch | `x86_64` |
| Mask / ReplaceMask | *(空)* |

**Find（79 bytes）**

```
554889e5415741564154534889cb4189d64989f74989fc488b87c8000000488b7848e8414e0200498b8424c8000000f64068017411b1018888b00000004489b0b4000000880b488b7848e8234e0200
```

**Replace（79 bytes）**

```
554889e5415741564154534889cb4189d64989f74989fce933000000909090909090909090909090909090909090909090909090909090909090909090909090909090909090909090909090909090
```

替换语义（等价于把函数体"短路"）：

1. 保留前 23 字节 prologue（`push rbp / mov rbp,rsp / push r15,r14,r13,r12 / push rbx / mov rbx,rdi …`）；
2. 在偏移 `0x17` 处改成 `e9 33 00 00 00`，即 `jmp +0x33` → 跳到 `0x4f`，那里是**父类 `IOService::didTerminate` 的 tail-call 入口**；
3. 中间 51 字节全部 `90`（NOP），把原来那段 `mov rdi,[rax+0x48]` 彻底跳过。

> 目标是"让 IOHIDDevice 自己的清理逻辑不执行、直接交给父类"，而不是试图去补 `_reserved`
> （这个指针在时序里已经不可靠，补哪个字段都会在别的路径再炸）。
> 补丁来源：远景论坛 Surface Pro 7 同内核版本帖 <https://bbs.pcbeta.com/forum.php?mod=viewthread&tid=2087238>，
> 其 Find/Replace 十六进制与本机采用值一致，本机已实测生效。

---

## 四、怎么确认"打中的是那一条"

> **先纠正一个常见误解**：OpenCore 的 `Kernel → Patch` 是**在内存里**改内核文本，
> **不会写回磁盘上的内核缓存**。所以磁盘上的 `BootKernelExtensions.kc` 里**永远**能找到原始 Find 串，
> 看到"Find 还在"不代表补丁没生效 —— 反过来，磁盘上只有"Replace 串"才说明有人手工改过 kc，那反而是错的。

所以定位校验与生效校验要分开做（`scripts/check-hid-patch.sh` 已把两者都自动化）：


1. **Find 串在系统内核集合里必须唯一**：
   ```bash
   KC=/System/Library/KernelCollections/BootKernelExtensions.kc
   B=$(printf '554889e5415741564154534889cb4189d64989f74989fc488b87c8000000488b7848e8414e0200498b8424c8000000f64068017411b1018888b00000004489b0b4000000880b488b7848e8234e0200' | xxd -r -p | xxd -p -c 9999)
   xxd -p -c 9999 "$KC" | grep -o "$B" | wc -l     # 期望 1
   ```
   本机结果：**1 次，fileoff = 0x2502622**（`BootKernelExtensions.kc` 67551232 字节）。
2. **偏移 `0x1e` 的字节是 `48 8b 78 48`**：`xxd -s $((0x2502622+0x1e)) -l 4 "$KC"`。
3. **补丁生效后 `kextstat` 里 IOHIDFamily 仍是 Apple 原版**（我们不替换 kext，只改内核缓存里的字节），
   所以"看不见变化"是对的；真正的验收是**拔键盘 5 次不重启**。

---

## 五、验收记录

| 动作 | 打补丁前 | 打补丁后 |
|---|---|---|
| 拆磁吸键盘 | panic（`didTerminate +0x1e`，CR2=0x48） | 正常：键盘设备消失，触屏/触摸板/USB 鼠标继续可用 |
| 反复拆装 3 次 | 每次必崩 | 无 panic（`/Library/Logs/DiagnosticReports` 无新增 `Kernel-*.panic`） |

---

## 六、边界与回退

- **只对 25.x 有效**（`MinKernel 25.0.0 / MaxKernel 25.99.99`），15.8.5（Darwin 24）不会被这条补丁影响；
- 换 macOS 小版本（例如 26.1 → 26.2）后**必须重新核对**：Apple 会改函数体，
  Find 串若不再唯一命中，补丁会自动不生效（不会把系统搞坏），但拔键盘的 panic 会回来；
- 回退：`config.plist` 里把这条 patch 的 `Enabled` 改 `false` 即可，无需动 kext；
- 本机 `config.plist` 备份：`config.plist.备份_拔键盘panic前_*.plist`（同目录）。

---

## 七、同类问题的通用套路（值钱的不是这 79 个字节）

遇到"某个动作 → 立刻 panic，回溯里只有一个 Apple kext 的 `+0x??`"时：

1. 从 panic 里拿 **CR2 + 寄存器**，反推是哪一条访存指令出错（本例 `[rax+0x48]`、`rax=0`）；
2. 在内核缓存里搜**该函数前后 30–100 字节的机器码**当 Find 串（越长越不会误伤）；
3. Replace 保留 prologue + 跳到父类/直接 `xor eax,eax; ret`，其余 NOP；
4. 用 `MinKernel/MaxKernel` 把补丁限制在出问题的系统版本上；
5. 验收靠"重复触发动作 N 次"，不是靠看日志。
