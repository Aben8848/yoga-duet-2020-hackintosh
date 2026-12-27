# 18 · Tahoe 26 上的无线：itlwm 2.3.0 失效 → ForbiddenItlwm 0.8.0-alpha.2

> 15.8.5 那套 `itlwm 2.3.0 + HeliPort` 在 26 上**不能用**。本文记录为什么、换成什么、怎么验证。

---

## 一、现象（26 装好第一次进桌面）

- 菜单栏没有 Wi-Fi 图标，**系统设置 → 网络里也没有 Wi-Fi 项**；
- `ioreg` 里 `ForbiddenItlwm` / `itlwm` 都没挂上接口，`ifconfig` 只有 USB 网卡；
- 手动开 HeliPort（15.8.5 时代装的）→ 显示"itlwm 未运行"，点连接没反应；
- `kmutil showloaded` 里 `itlwm 2.3.0` 曾经在，但**不出 `IO80211Interface`，也不出 `IOEthernet` 接口**。

结论：**上游 `itlwm 2.3.0` 的内核接口在 Darwin 25 上已经对不上**（Apple 改了这一层的注册路径），
不是配置错，也不是 kext 没加载。

---

## 二、处理：换 Tahoe 构建的 ForbiddenItlwm

| 项 | 值 |
|---|---|
| kext | `ForbiddenItlwm.kext` |
| Bundle ID | `com.retropineaple.ForbiddenItlwm` |
| 版本 | **0.8.0**（alpha.2，Tahoe 构建） |
| 分域 | `MinKernel 25.0.0`（只给 26；15.8.5 仍用 `itlwm 2.3.0`，`MaxKernel 24.99.99`） |
| 客户端 | **不需要 HeliPort**（`HeliPort.app` 已从 26 上删除；15.8.5 卷上的副本可自行处理） |

装好后本机实测状态：

```
networksetup -listallhardwareports
Hardware Port: Wi-Fi          Device: en0
networksetup -getairportpower en0  →  Wi-Fi Power (en0): On
ioreg -l -w0 | grep -c IO80211Interface  →  2
```

- **系统 Wi-Fi 面板直接可用**：能扫到 AP、能输密码、能自动重连，不需要第三方客户端；
- `en0` 是标准 `Wi-Fi` 硬件端口（不是 15.8.5 时代那个"以太网"伪装），
  所以**"网络"面板、菜单栏图标、位置/代理设置全部正常**；
- 仍然**没有 AWDL**（`-itlawdloff` 保留在 boot-args 里）→ 隔空投送 / 接力 / iPhone 热点仍不可用，
  这条和 15.8.5 一致，见 `docs/14`。

---

## 三、boot-args 里和无线有关的两个参数

现役 boot-args：

```
-v debug=0x100 keepsyms=1 -igfxblt alcverbs=1 -ibtcompatbeta revpatch=sbvmm -alcbeta -itlawdloff itlwm_he=1
```

| 参数 | 作用域 | 说明 |
|---|---|---|
| `-itlawdloff` | 无线 | 关掉 AWDL 相关路径（本机保留，避免连上后周期性掉线） |
| `itlwm_he=1` | 无线 | ForbiddenItlwm 的 Tahoe 构建按其项目说明需要带这个开关 |

> 这两个参数**只影响 25.x 的 ForbiddenItlwm**；15.8.5 的 itlwm 2.3.0 会忽略它们（同一份 NVRAM 两系统共用）。

---

## 四、验证与排查顺序（下次换版本照这个来）

1. `kmutil showloaded | grep -i itlwm` —— 确认**只有一套** Wi-Fi kext 被加载（两套同时开会抢设备）；
2. `ioreg -l -w0 | grep -c IO80211Interface` —— 大于 0 才说明走了原生路径；
3. `networksetup -listallhardwareports | grep -A1 "Wi-Fi"` —— 端口名必须是 `Wi-Fi`；
4. 能扫到 AP 但连不上 → 先关掉"私有 Wi-Fi 地址"，再试 `sudo ifconfig en0 down/up`；
5. 连上后掉线 → 确认 `-itlawdloff` 在、关掉"低数据模式"，否则按 `docs/14` 走 USB-C 有线方案。

---

## 五、边界

- 隔空投送 / 接力 / 通用剪贴板：**仍然不可用**（无 AWDL，这是 itlwm 系的天花板）；
- 换博通卡仍不可行：AX201 是 CNVio2，博通走 PCIe，协议与针脚都不兼容（`docs/14` 已论证）；
- 系统升级到 26.x 新小版本后，ForbiddenItlwm 可能要跟新构建；升级前留好旧 kext 与 `config.plist`。
