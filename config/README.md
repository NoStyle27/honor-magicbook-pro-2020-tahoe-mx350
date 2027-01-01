# config/ 文件说明

## 方案 A —— 当前推荐：iGPU 主渲染 + MX350 headless Metal

| 文件 | 用途 |
|---|---|
| `config.igpu-primary.template.plist` | 方案 A 的 OpenCore 配置模板（已脱敏）。**iGPU 不能设 `class-code`**，没有 `disable-external-gpu`，不加载 `-wegnoegpu`；dGPU DeviceProperties 已含 `IOName`/`name="#display"`（睡眠必需，必须保留） |
| `nvmtl-allow.igpu-primary.txt` | 方案 A 的 `/Library/GPUBundles/nvmtl-allow.txt`；顶部 deny `WindowServer`、Dock、SystemUIServer、iconservicesagent 等系统 UI，只让应用用 MX350 |
| `boot-args.igpu-primary.txt` | 方案 A boot-args（含 `-ppost pga_pcie3=1 pg106accel_display=0 -nmintelfboff`，**没有** `pga_panel` / `pga_stage`） |

## 方案 B —— 历史：MX350 接管内屏（不推荐日常使用）

| 文件 | 用途 |
|---|---|
| `config.template.plist` | 方案 B OpenCore 配置模板（已脱敏；iGPU 有 `class-code 00800500`） |
| `nvmtl-allow.txt` | 方案 B 的 allowlist（WindowServer 允许用 NVMTL） |
| `boot-args.mx350-primary.txt` | 方案 B boots-args（含 `pga_panel=1 pga_stage=3`） |
| `optional-solution-b/com.mx350.sleepguard.plist` | **仅方案 B** 的历史防睡眠守护（`disablesleep=1`）。方案 A 睡眠已正常，**不要安装** |

## 共用 / 回退

| 文件 | 用途 |
|---|---|
| `config.safe-igpu.template.plist` | iGPU 安全回退模板：`-wegnoegpu -nmintelfboff`、`SSDT-Disable-DGPU=True`、不加载 PascalGPU |
| `nvrm610.conf` | `/Library/GPUBundles/nvrm610.conf` 的值（两方案共用） |
| `launchdaemons/com.mx350.lockwallpaper-guard.plist` | 把 4K 锁屏快照降回 1080p 的守护（两个方案可保留） |
| `usr_local_sbin/mx350-lockwallpaper-guard.sh` | 上项守护的脚本 |
| `launchdaemons/com.mx350.dgpu-wake-reset.plist` | 唤醒后恢复 MX350 的 LaunchDaemon（方案 A 必需；PMU 未 ready 时 reset，ready 时恢复 NAFLL） |
| `usr_local_sbin/mx350-dgpu-wake-reset.sh` | 上项守护的脚本（runtime 同时装 `/usr/local/sbin/mx350-dgpu-wake-reset`） |
| runtime `usr/local/sbin/mx350-cpclose` | reset busy 时以特权 cp-close 释放活跃 NVK 会话（源码见 patches/source） |
| runtime `usr/local/sbin/listmetal` | reset 后的 Metal probe，使 NVK/PMU 就绪；已在 allowlist 中 |

> ⚠️ 模板不是即插即用：`PlatformInfo → Generic` 的 `SystemSerialNumber / MLB / SystemUUID / ROM` 必须用 GenSMBIOS 重新生成，`SystemProductName = MacBookPro16,1`，再 `ocvalidate`。
> ⚠️ 不要把 A、B 的配置混用。A 的 `class-code` 必须删掉、WindowServer 必须被 allowlist deny，否则会出现“卡+玻璃消失”或登录崩溃循环。详见 [../docs/07-two-solutions.md](../docs/07-two-solutions.md)。
> ⚠️ 睡眠：方案 A 已恢复正常（`SleepDisabled=0`），**不要安装/启用 sleepguard**；`com.mx350.sleepguard` 只属于历史方案 B。方案 A 必须保留 dGPU 的 `IOName`/`name="#display"` spoof 与 `com.mx350.dgpu-wake-reset`；不要用 `Block IONDRVSupport` 代替。
