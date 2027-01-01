# HONOR MagicBook Pro 2020（HBB-WX9）· macOS 26.7.3 Tahoe · MX350 黑苹果实战

> 同型号、同配置的 **HONOR MagicBook Pro 2020**（i5-10210U + Intel UHD 630 + NVIDIA MX350 `10de:1c94` + 16.1″ 1920×1080 eDP）在 macOS 26.7.3 (25G342) 上的 OpenCore + MX350 Metal 驱动补丁、安装说明与性能记录。

本仓库是从一台真实长期调试的机器上整理出来的**可复现指南和本地补丁集**，不是完整 macOS 镜像，也不含任何 NVIDIA 专有固件、Apple 系统二进制或他人私有数据。

## ⬇️ 直接下载（已打包）

**GitHub Release v1.3（所有文件都在这一页）：<https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.3>**

> ⚠️ 旧版 [v1.2](https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.2) 作为**有睡眠缺陷的历史记录**保留；它没有 `IOName`/`name` spoof 和唤醒恢复守护。请只用 v1.3。

> 🚀 **只想下载一个文件**：用 CI 合并的 [`mx350-tahoe-all-in-one-v1.3.tar.gz`](https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/download/v1.3/mx350-tahoe-all-in-one-v1.3.tar.gz)（约 133 MB）。解压后同时得到 **runtime** 和 **完整 OpenCore EFI**，不用去别处找 kext、工具或 EFI。
>
> ⚠️ 唯一不能打包的是 **NVIDIA 580.196.11 固件 `fw580`**（许可原因），需按 docs/02 从合法来源放入 `/usr/local/share/pascalgpu/fw580`；其余都在这一个 Release 里。

| 下载 | 大小 | 内容 |
|---|---:|---|
| [mx350-tahoe-runtime-v1.3.tar.gz](dist/mx350-tahoe-runtime-v1.3.tar.gz) | 约 60 MB | `/Library/GPUBundles`（NVMTLDriver + nvmtl）、已编译的 NMIntelFB/PG106Accel、`/usr/local` 工具、6 个 LaunchDaemon（含 `com.mx350.dgpu-wake-reset`）、文档与安装脚本 |
| [mx350-tahoe-efi-v1.3.tar.gz](dist/mx350-tahoe-efi-v1.3.tar.gz) | 约 73 MB | **完整 OpenCore EFI**：完整 `EFI/`（ACPI / Drivers / Kexts / Resources / Tools / OpenCore.efi）；只带脱敏 config 模板，不含个人 SMBIOS；这就是本机 EFI 的打包 |
| [mx350-tahoe-source-v1.3.tar.gz](dist/mx350-tahoe-source-v1.3.tar.gz) | 约 0.4 MB | 源码、补丁、prebuilt、中文文档的完整快照（`.git`/`dist` 除外） |
| [dist/SHA256SUMS.txt](dist/SHA256SUMS.txt) | — | 下载后先 `(cd dist && shasum -a 256 -c SHA256SUMS.txt)` |

> 固件不进包（遵守上游与 NVIDIA 许可）：需要按 docs/02 从合法的 Linux 固件/NVIDIA 580.196.11 提取 `fw580` 到 `/usr/local/share/pascalgpu/fw580`。  
> 包内程序与文档的许可/版权仍属于各自作者；请保留 `LICENSE`、`THIRD_PARTY_LICENSES.md`、`CREDITS.md`。

## 🤖 这个项目最好交给 AI Agent 使用

它要改内核集合、kext、EFI、SMBIOS，并不适合“双击安装”。**推荐把本仓库链接丢给你使用的 coding agent**，让它先读：

- **[AGENTS.md](AGENTS.md)** — 硬条件、不要做的事、安装/回退顺序和成功判定
- **[agent-manifest.json](agent-manifest.json)** — 机器可读的目标机器、文件校验值、期望 UUID/检查项
- **[llms.txt](llms.txt)** — 一张给模型的文档索引

`AGENTS.md` 开头有可以复制给 agent 的一句话提示。Agent 必须先运行 `bash scripts/preflight.sh`、确认有 iGPU 安全 U 盘 EFI、做备份，然后才能动手。

---

## 两种方案（先选这个）

| | **方案 A — 当前推荐、本机正在用** | **方案 B — 历史路线，不推荐日常用** |
|---|---|---|
| 内屏 | Apple 原生 `AppleIntelCFLGraphicsFramebuffer`，Metal 3 | `NMIntelFB` 接管 eDP |
| WindowServer | **Intel UHD 630** | MX350（NVMTL → NVK） |
| MX350 | **headless Metal 设备**（`PG106AccelDisplay=No`, `flips=0`） | 合成内屏 + CPU 拷贝到 RAM 扫描缓冲 |
| 桌面 | iGPU 原生：顺滑、Liquid Glass 正常（2026-12-30 实测） | 18–25 fps（Electron 有负载时）；仍不稳定 60 |
| 稳定性 | 2026-12-30 23:12 起运行 20 分钟无 WindowServer 崩溃，登录正常 | 有 `pipeline: Vulkan is not up` 崩溃循环和 `waiting for PG106FB` 启动竞态 |
| 怎么开 | `config/config.igpu-primary.template.plist` + `config/nvmtl-allow.igpu-primary.txt` | `config/config.template.plist` + `config/nvmtl-allow.txt` |

> **方案 A 是“不破坏 iGPU 60fps 与稳定性”前提下目前的最优可用解。**
> 它不是把独显压到 100%：`MTLCreateSystemDefaultDevice()` 仍是 Intel，只有支持 `MTLCopyAllDevices()` 的应用才能选 MX350。
> 我们同一 Metal kernel 实测 MX350 还比 iGPU 慢 2.6–3.6 倍（见 docs/07）；所以**不要为了用而用**。

### 方案 A 相对纯 iGPU 基线

纯 iGPU 基线（`config/config.safe-igpu.template.plist`）不加载 MX350，也不运行 `PascalGPU` / `PG106Accel`。方案 A 在相同 iGPU 桌面之上，增加一个只能由应用显式选择的 headless Metal 设备。

| 对比项 | 纯 iGPU 基线 | 方案 A：iGPU 显示 + MX350 headless |
|---|---|---|
| 内屏、WindowServer、Liquid Glass | iGPU 原生 | 相同：仍由 iGPU 原生负责 |
| Metal 设备 | 1 个（Intel） | 2 个：Intel 仍是默认设备，MX350 供支持枚举的应用显式选择 |
| 应用自动用到 MX350 | 否 | 否；不是自动 offload，只增加可选设备 |
| 简单 Metal 计算实测 | 更快 | 同一测试中慢约 2.6–3.6 倍；不能保证通用加速 |
| 隔空投送、音视频、触控板、窗口动画 | 正常 | **实测与纯 iGPU 基线一致**（AirDrop 正常） |
| 睡眠 / 合盖睡眠 | 正常 | 正常，但必须保留 dGPU `IOName`/`name="#display"` spoof 和 `com.mx350.dgpu-wake-reset`（纯 iGPU 不需要） |
| 配置复杂度 | 较低 | 多 PascalGPU/PG106Accel、DeviceProperties、allowlist、唤醒守护 |

**怎么选：** 只需要稳定桌面和睡眠、不打算显式让应用选择 MX350，就用纯 iGPU 基线；确实有能枚举 Metal 多设备并选择 MX350 的应用，再采用方案 A。方案 A 的价值是“不改动原生 iGPU 体验的前提下多一个可调用设备”，不是让所有应用自动加速。

### 方案 A 当前状态（2027-01-02 04:20，含 7 轮睡眠/唤醒验证）

- ✅ iGPU：`AppleIntelCFLGraphicsFramebuffer 24.0.5` + `AppleIntelKBLGraphics`，Metal 3，1920×1080；WindowServer 约 20% CPU，玻璃/动画已恢复
- ✅ WindowServer 被 allowlist 明确 deny：`NVMTLDriver: denied by list: no device for WindowServer`
- ✅ `PG106AccelState = "Metal offered, headless"`、`PG106AccelDisplay=No`、`PG106AccelMode = headless (pg106accel_display=0)`、`flips=0`
- ✅ `MTLCopyAllDevices()`：Intel UHD 630（默认）+ MX350 (PascalGPU) (NVMTL over … NVK GP107)
- ✅ 在 MX350 上跑通 4M/8M 元素 Metal 计算并校验结果（设备真的被调用）；同时发现其耗时是 iGPU 的 2.6–3.6 倍
- ✅ 电池、Wi‑Fi、蓝牙、**隔空投送（AirDrop）**、内建音频输出、触控板/键盘；锁屏/登录窗颜色正常（l10r 修复保留）。隔空投送及窗口动画等原生体验与纯 iGPU 基线一致
- ✅ 睡眠/合盖睡眠已恢复正常（2026-12-31 修复）：在 dGPU DeviceProperties 同时设置 `IOName = "#display"` 和 `name = "#display"`，让 `IONDRVFramebuffer` 不再挂到 MX350；`IONDRVFramebuffer=0`、`AppleClamshellCausesSleep=Yes`。iGPU 的 `AppleIntelCFLGraphicsFramebuffer` 与 `AppleBacklightExpert` 正常；`SleepDisabled=0`，sleepguard 仍不安装。
- ✅ 睡眠唤醒后的 MX350 自动恢复：`com.mx350.dgpu-wake-reset` 在唤醒后按需执行 `mx350-cpclose` / `pascalgpuctl reset` / Metal probe / `nafll-init`；若 cp-close 也 busy，会卸载并重载 `PG106Accel`。**2027-01-02 04:05:40、04:08:49、04:11:17 三次连续合盖唤醒均自动恢复**，Metal 设备仍为 Intel + MX350，compute 校验通过（完整 7 轮见 docs/07）。
- ⛔ 内建麦克风、摄像头不可用（设备可枚举，但采集不工作）。这是本项目尚未修复的已知缺陷，不代表其他机器或所有使用者都不需要该功能
- ⛔ MX350 NVDEC/NVENC 在硅片上是 0 个物理引擎；硬件视频解码只能用 CPU
- ⚠️ 目前没有普通应用在后台自动用 MX350；需要 app 显式选择（详见 [docs/07-two-solutions.md](docs/07-two-solutions.md)）
- ⚠️ 不要移除 runtime 中的 `com.mx350.dgpu-wake-reset`，也不要删除模板里 dGPU 的 `IOName`/`name` 属性；否则唤醒后 MX350 会留在 `PS-pmu580-ready=No`，`vkCreateDevice` 失败。

### 方案 B（历史，不建议）

MX350 通过 `PascalGPU` + `NVMTLDriver`（Metal→Vulkan→NVK）参与系统合成，内屏由 Intel 显示引擎扫描输出，但每帧有 `ram_wait`（12–39ms）+ CPU copy 3.4ms：

- ✅ 1920×1080；有硬件光标、亮度控制、亮度键；16.1″ 屏幕尺寸正确
- ✅ 锁屏 l10r 颜色、EDID、亮度探针等修复都是在这个方案里验证的
- ⚠️ 桌面合成 18–25 fps（DSH/Electron 有负载时）；暂停 Electron 的轻量动画平均 ~53 fps；不是稳定 60
- ⚠️ 锁屏动态航拍壁纸需换成静态 1080p 图（本仓库带脚本）
- ⛔ 曾多次出现 WindowServer `COREANIMATION: pipeline: Vulkan is not up in this process` → `CoreDisplay` 断言崩溃循环
- ⛔ 启动竞态：`PG106Accel` 错过 `NMIntelFB` publish → `waiting for PG106FB`，`PS-pmu580-ready` 永不出现；曾导致整机必须强制重启
- 仅建议作为实验/对照；先读 [docs/07-two-solutions.md](docs/07-two-solutions.md)

---

## 本机最终状态（2026-12-31 05:45，方案 A）

| 项目 | 值 |
|---|---|
| 系统 | macOS 26.7.3 (25G342)，x86_64 |
| CPU / 内存 | i5-10210U（4C8T，约 2.43 GHz）/ 16 GB |
| 内屏 | 16.1″ eDP 1920×1080，AppleIntelCFLGraphicsFramebuffer + Metal 3 |
| 独显 | NVIDIA MX350 `10de:1c94`，2 GB GDDR5，PCIe Gen3 x4；**headless Metal accelerator** |
| 引导 | OpenCore 1.0.8，SMBIOS `MacBookPro16,1` |
| 当前 config | `config.igpu-primary.template.plist`（已脱敏）；实际文件在 EFI |
| boot-args | `… -nmintelfboff pg106accel_display=0`（完整见 `config/boot-args.igpu-primary.txt`） |
| PG106Accel | 0.3.3 / UUID `8175832A-…` / `PG106AccelState="Metal offered, headless"` / Display No / flips 0 |
| PascalGPU | 0.46.3-v7.1.3 / UUID `F38F3252-…` |
| NMIntelFB | 0.2.8 / UUID `58BF6ABA-…`（kext 在 AuxKC；方案 A 不接管 iGPU 显示） |
| 已验证的 Metal 设备 | 2：Intel UHD 630（默认，lowPower）+ NVIDIA MX350（NVMTL over NVML…NVK GP107） |
| 睡眠 | ✅ 方案 A 正常：`SleepDisabled=0`；不要 sleepguard；保留 dGPU `IOName`/`name=#display` 与 `com.mx350.dgpu-wake-reset`；唤醒后自动恢复 MX350 |

---

## 仓库里有什么

```
README.md                     本文件
AGENTS.md                     给 AI Agent 的入口：硬规则、执行顺序、验证表
llms.txt                      给 LLM 的文档索引
agent-manifest.json           机器可读的目标/校验/验收条件
CREDITS.md                    所有上游来源、引用与鸣谢
THIRD_PARTY_LICENSES.md       上游项目自带的三方许可说明（原样保留）
LICENSE                       GPL-3.0（与上游一致）
dist/                         可直接下载的 runtime / EFI / source 打包 + SHA256SUMS
docs/
  01-system-overview.md       硬件/软件清单、什么是“本机最终状态”
  02-install-guide.md         安装步骤（主要描述方案 B；方案 A 见 07）
  03-troubleshooting.md       黑屏/不配对/锁屏色偏/睡眠等排错与救砖
  04-performance.md           实测 FPS、iGPU/headless MX350 基准、还能优化什么
  05-sources-and-versions.md  版本、校验和、上游 commit/issue 索引
  06-changelog.md             本次从 10-15 fps 走过来时的关键提交记录
  07-two-solutions.md         ⭐ 两个方案的差异、切换与当前推荐（先看）
  08-release-notes-v1.2.md   v1.2 历史缺陷记录（不要用于安装）
  09-release-notes-v1.3.md   v1.3 当前发布说明（睡眠唤醒稳定化）
config/
  config.igpu-primary.template.plist  方案 A（推荐）脱敏配置模板
  config.template.plist       方案 B（历史）脱敏配置模板
  nvmtl-allow.igpu-primary.txt  方案 A 的 allowlist（deny WindowServer 等 UI）
  boot-args.igpu-primary.txt  方案 A boot-args
  boot-args.mx350-primary.txt 方案 B boot-args
  nvrm610.conf / nvmtl-allow.txt
  launchdaemons/              lockwallpaper-guard、dgpu-wake-reset 等 LaunchDaemon（方案 A 不装 sleepguard）
  optional-solution-b/        历史方案 B 用的 sleepguard（A 不要安装）
  usr_local_sbin/mx350-lockwallpaper-guard.sh
patches/
  NMIntelFB-0.2.8-magicbook-pro-2020.patch   （对上游 0.2.8 源码）
  PG106Accel-0.3.3-magicbook-pro-2020.patch  （对上游 0.3.3 源码）
  source/…                    打好补丁后的完整 GPL 源码（含 mx350-dgpu-wake-reset 唤醒恢复守护）
  README.md                   补丁应用顺序与编译命令
prebuilt/
  NMIntelFB.kext   PG106Accel.kext          本机验证过的最终二进制
scripts/
  verify-state.sh              一键检查 UUID/配对/亮度/EDID/睡眠状态
  preflight.sh                 安装前的只读硬件/系统/回退条件检查
  install-runtime.sh           从 dist runtime 包安装并重建 AuxKC
  install-efi.sh               把 EFI 包复制到挂载的 EFI 分区（保留现有 config）
  measure-fps.py               采样 PG106AccelStats 得到 fps/ram_wait/ram_copy
  install-local-kexts.sh       把 prebuilt 安装到 /Library/Extensions 并重建 AuxKC
  build-from-source.sh         从上游源码应用 patch 并编译（需要 SDK）
```

---

## 关键补丁（都在本仓库 docs/06-changelog.md 有完整经过）

1. **NMIntelFB 的 gamma-scale 应答**（frame 级 `gslr/gslg/gslb` + 连接级 `rgsc/ggsc/bgsc`，3-word 协议）——补上 `GetThermalCompensationAttributes` 的缺失。
2. **亮度 probe 参数**（`brightness-probe` / `linear-brightness-probe`，修正 `IODisplay` 只传子字典导致 `kIOReturnError` 的 bug）——消除 `GetUserBrightness` 每秒报错。
3. **eDP EDID + 物理尺寸**：`imageWidth=356 / imageHeight=200` 修正 30.5″ → 16.1″；`buildEdpEdid()` 返回 128B EDID；`kConnectionSupportsLLDDCSense/HLDDCSense` 放行 `value==NULL` 的 DDC 探测。
4. **PG106Accel 配对重试**（0.3.3-pgafix）：`pgaKif` INFO 上下文放行、配对失败重试 50 次、诊断属性。
5. **PG106Accel 无 plane 事务委派**：不再吞掉 `getPlaneIOSurface(0,0)==nullptr` 的 display-pipe 事务，交给 IOAcceleratorFamily2 基类（保底路径）。
6. **★ 锁屏色偏的最终修复：`l10r` 10-bit → 8-bit 转换**。Tahoe 只把登录窗/锁屏合成成 `l10r`（ARGB2101010）。上游 PG106Accel 的 `PgaXr10Lut` 用的是 `(i-384)>>1` 的扩展范围曲线（512→64，正确 128），把锁屏压得又暗又高对比。改为 NullMoth 的「每通道取 10 位的高 8 位」公式后锁屏颜色恢复。
7. **锁屏壁纸**：Aerial 动态壁纸的 4K 截图走 MPS Lanczos，NVMTL 翻译 imageblock 非线性格子失败 → 色阶块/抽动。把 wallpaper Store 的 `Idle` 也换成静态 1080p 图并加 `lockwallpaper-guard`。
8. **睡眠 / 唤醒**：dGPU 的 `IONDRVFramebuffer` 会让 `AppleClamshellCausesSleep=No`；同时 spoof dGPU `IOName` 与 `name` 为 `#display` 后它不再挂载，`AppleClamshellCausesSleep=Yes`。唤醒后由 `com.mx350.dgpu-wake-reset` 自动 reset/POST GPU、恢复 PMU/NAFLL，使 MX350 继续可调用。**不装 sleepguard、`SleepDisabled=0`**；仅历史方案 B 保留 optional 配置。见 [docs/07-two-solutions.md](docs/07-two-solutions.md)。

---

## 快速开始（同型号）

> ⚠️ 仅适用于 **相同的 HONOR MagicBook Pro 2020 HBB-WX9 / i5-10210U / MX350 10de:1c94 / 1920×1080 eDP**。其它型号、其它屏幕（2K/4K/16:10）需要重新计算物理尺寸和 EDID，直接套用可能黑屏。

1. 先按 OpenCore 的标准流程装好一台 **只走 UHD 630 的 iGPU 安全基线**，并准备一个能进 iGPU 系统的 U 盘 EFI 备份。不要跳过这一步。
2. 下载同一个 Release 里的 **runtime** 和 **完整 OpenCore EFI** 包（本仓库 `dist/` 同内容），先用 `(cd dist && shasum -a 256 -c SHA256SUMS.txt)` 校验；按 docs/02 从合法来源准备 NVIDIA 固件 `fw580`（包内不含）。
3. 解压 runtime 包，运行 `sudo bash scripts/install-runtime.sh`（已含编译好的 NMIntelFB/PG106Accel；想自己编译再用 `patches/` 与 `build-from-source.sh`）。EFI 包用 `sudo bash scripts/install-efi.sh /Volumes/EFI` 或手动部署。
4. **方案 A（推荐）**：用 `config/config.igpu-primary.template.plist`，去掉 iGPU 的 `class-code`、移除 `disable-external-gpu` 与 `-wegnoegpu`，按 `config/boot-args.igpu-primary.txt` 设置，并用 `config/nvmtl-allow.igpu-primary.txt` 覆盖 `/Library/GPUBundles/nvmtl-allow.txt`。**模板还包含 dGPU DeviceProperties `IOName`/`name = "#display"`，两行必须保留。** 加自己的 SMBIOS 后写回 `config.plist`。方案 B 的历史配置/开关见 docs/07。
5. 部署、重建 AuxKC、重启，然后运行 `scripts/verify-state.sh` 检查；方案 A 应看到 `PG106AccelState=Metal offered, headless`、`PG106AccelDisplay=No`、iGPU 为 AppleIntelCFLGraphicsFramebuffer、`IONDRVFramebuffer=0`、`AppleClamshellCausesSleep=Yes`。`launchctl print system/com.mx350.dgpu-wake-reset` 应为 running。
6. 如遇任何问题：F12 从 U 盘的安全 iGPU EFI 进入，再按 [docs/03-troubleshooting.md](docs/03-troubleshooting.md) 回退。

**NVIDIA 固件、Apple 系统文件不在仓库里**；`docs/05-sources-and-versions.md` 记录了所有上游来源与版本，`dist/README.md` 说明每个压缩包怎么用。

---

## 性能一句话

- **方案 A（当前）**：桌面仍由 iGPU 原生 Metal 渲染，体感恢复顺畅、Liquid Glass 正常；MX350 作为 headless Metal 设备可被应用选择，但同一简单 Metal kernel 实测 iGPU 8.46ms vs MX350 22.31ms（16×FMA），2M×512 次 FMA 是 12.78 vs 46.44ms —— **当前 MX350 不适合当通用加速器**。
- **方案 B（历史）**：MX350 接管内屏，桌面 18–25 fps（DSH/Electron 负载时），暂停 Electron 的轻量动画平均 ~53fps，`ram_wait` 12–39ms；并出现过 WindowServer/CoreDisplay 崩溃循环和启动竞态。详细数据见 [docs/04-performance.md](docs/04-performance.md)。

---

## 许可与致谢

- 本仓库的本地补丁与文档以 **GPL-3.0-only** 发布，与 `meqinxi-hub/mx350-macos-driver`、`nullmoth/nvidia-macos-driver` 的许可一致。
- 主要上游与所有引用见 [CREDITS.md](CREDITS.md) 与 [docs/05-sources-and-versions.md](docs/05-sources-and-versions.md)。
- **最该感谢的是 [meqinxi-hub](https://github.com/meqinxi-hub/mx350-macos-driver)**（大部分 MX350 驱动的作者）和 **[NullMoth](https://github.com/nullmoth/nvidia-macos-driver)**（NVMTL/NVK 桥、NMIntelFB/PG106Accel 的上游）。也感谢 **Acidanthera、OpenIntelWireless、VoodooI2C、Mesa、LLVM、Khronos** 等项目的作者——没有他们，就没有这个项目。完整名单见 [CREDITS.md](CREDITS.md)。

## 免责声明

本项目是个人 Hackintosh 实验记录，与 Apple、NVIDIA、HONOR 无任何关联，不分发任何受版权保护的专有软件/固件。修改 EFI、kext、内核集合有数据丢失或无法启动的风险。请先备份，自担风险。
