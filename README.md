# HONOR MagicBook Pro 2020（HBB-WX9）· macOS 26.7.3 Tahoe · MX350 黑苹果实战

> 同型号、同配置的 **HONOR MagicBook Pro 2020**（i5-10210U + Intel UHD 630 + NVIDIA MX350 `10de:1c94` + 16.1″ 1920×1080 eDP）在 macOS 26.7.3 (25G342) 上的 OpenCore + MX350 Metal 驱动补丁、安装说明与性能记录。

本仓库是从一台真实长期调试的机器上整理出来的**可复现指南和本地补丁集**，不是完整 macOS 镜像，也不含任何 NVIDIA 专有固件、Apple 系统二进制或他人私有数据。

## ⬇️ 直接下载（已打包）

**GitHub Release v1.1（Assets 里有以下四个文件）：<https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.1>**

| 下载 | 大小 | 内容 |
|---|---:|---|
| [mx350-tahoe-runtime-v1.0.tar.gz](dist/mx350-tahoe-runtime-v1.0.tar.gz) | 66 MB | `/Library/GPUBundles`（NVMTLDriver + nvmtl）、已编译的 NMIntelFB/PG106Accel、`/usr/local` 工具、6 个 LaunchDaemon、文档与安装脚本 |
| [mx350-tahoe-efi-v1.0.tar.gz](dist/mx350-tahoe-efi-v1.0.tar.gz) | 74 MB | 同型号可用 `EFI/`（ACPI / Drivers / Kexts / Resources / OpenCore.efi）；**只有脱敏 config 模板，没有个人 SMBIOS** |
| [mx350-tahoe-source-v1.0.tar.gz](dist/mx350-tahoe-source-v1.0.tar.gz) | 约 0.4 MB | 源码、补丁、prebuilt、中文文档的完整快照（`.git`/`dist` 除外） |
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

## 先看结论

这台机器现在已经可以**日常使用**：

- ✅ MX350 通过 `PascalGPU` + `NVMTLDriver`（Metal→Vulkan→NVK）参与系统合成，内屏由 Intel Gen9 显示引擎扫描输出
- ✅ 1920×1080；有硬件光标、亮度控制、亮度键
- ✅ 16.1″ 屏幕物理尺寸识别正确（356 × 200 mm）
- ✅ 电池、Wi‑Fi、蓝牙、内建音频输出、触控板/键盘正常
- ✅ 锁屏/登录窗颜色正常（`l10r` 10-bit → 8-bit 转换已修正）
- ✅ 无声卡爆音、无 GPU fault、无掉帧计数

**仍然存在的限制**（务必看 [docs/04-performance.md](docs/04-performance.md)）：

- ⛔ **S3 睡眠/唤醒还没有修好**。当前必须保持 `SleepDisabled=1`，不要手动点“睡眠”或合盖睡眠。
- ⛔ **内建麦克风、摄像头不可用**（设备能枚举、被系统识别，但实际采集不工作）。用户明确不需要此功能，所以没有修，也不要把它当“已验证正常”。
- ⚠️ 桌面合成在 DSH Desktop/Electron 有负载时约 **18–25 fps @ 1080p**；暂停 Electron 后轻量窗口 CA 动画可到 **40–79 fps（平均约 53）**，`ram_wait` 约 12 ms，**但仍不能稳定 60**；全屏内容更低。独显的 2D 桌面反而比 iGPU 慢是结构性的（见 [docs/04 §7](docs/04-performance.md#7-为什么-igpu-流畅换了-mx350-反而掉帧)）。
- ⚠️ MX350 的 NVDEC/NVENC 在硅片上被熔断（0 个物理引擎），视频解码由 CPU 完成。
- ⚠️ 锁屏动态航拍壁纸会触发 NVMTL 的 MPS Lanczos/imageblock 翻译限制；需要把锁屏 `Idle` 壁纸换成静态 1080p 图（本仓库带脚本）。
- ⚠️ 仅验证于 macOS 26.7.3 (25G342)。系统更新可能改变驱动 ABI，**不要盲目升级**。

---

## 本机最终状态（2026-12-30）

| 项目 | 值 |
|---|---|
| 系统 | macOS 26.7.3 (25G342)，x86_64 |
| CPU | Intel Core i5-10210U（4C8T，实测约 2.43 GHz，CPU_Speed_Limit=100） |
| 内存 | 16 GB |
| 核显 | Intel UHD 630（`ig-platform-id 0x3e9b0009`，`class-code 0x00800500`，作为显示桥） |
| 独显 | NVIDIA GeForce MX350 `10de:1c94`，2 GB GDDR5，PCIe Gen3 x4 |
| 内屏 | 16.1″ eDP，1920×1080，内建 |
| 引导 | OpenCore 1.0.8，SMBIOS `MacBookPro16,1` |
| 本地 NMIntelFB | 0.2.8 → UUID `58BF6ABA-BD95-34FD-8006-ADBF1BDDF829`，sha256 `c64bae64…` |
| 本地 PG106Accel | 0.3.3 → UUID `8175832A-8557-30E7-8AAF-E42AE0A19822`，sha256 `bac49aa2…` |
| 上游 PascalGPU | 0.46.3-v7.1.3 → UUID `F38F3252-D7E0-37E5-ABAF-64A59330FDEB` |
| AuxKC | sha256 `1e5ed15e…`（NMIntelFB 0.2.8 + PG106Accel 0.3.3 + HighPointIOP/RR + AppleMobileDevice） |
| GPU 时钟 | MCLK 2502 MHz，NAFLL 锁 1442.812 MHz，Vcore 800 mV，温度约 62 ℃ |
| 睡眠 | `SleepDisabled=1`，`sleep 0`，`displaysleep 0` |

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
  02-install-guide.md         从 iGPU 基线到 MX350 Metal 的完整步骤
  03-troubleshooting.md       黑屏/不配对/锁屏色偏/睡眠等排错与救砖
  04-performance.md           实测 FPS、相对 Windows 的估算、还能优化什么
  05-sources-and-versions.md  版本、校验和、上游 commit/issue 索引
  06-changelog.md             本次从 10-15 fps 走过来时的关键提交记录
config/
  config.template.plist       已脱敏的 OpenCore 配置模板（序列号等必须自己生成）
  boot-args.txt               最终 boot-args
  nvrm610.conf / nvmtl-allow.txt
  launchdaemons/              sleepguard、lockwallpaper-guard 两个 LaunchDaemon
  usr_local_sbin/mx350-lockwallpaper-guard.sh
patches/
  NMIntelFB-0.2.8-magicbook-pro-2020.patch   （对上游 0.2.8 源码）
  PG106Accel-0.3.3-magicbook-pro-2020.patch  （对上游 0.3.3 源码）
  source/…                    打好补丁后的完整 GPL 源码（方便直接阅读/编译）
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
8. **睡眠防护**：`pmset -a disablesleep 1` + LaunchDaemon（重启后也会重新设置）。

---

## 快速开始（同型号）

> ⚠️ 仅适用于 **相同的 HONOR MagicBook Pro 2020 HBB-WX9 / i5-10210U / MX350 10de:1c94 / 1920×1080 eDP**。其它型号、其它屏幕（2K/4K/16:10）需要重新计算物理尺寸和 EDID，直接套用可能黑屏。

1. 先按 OpenCore 的标准流程装好一台 **只走 UHD 630 的 iGPU 安全基线**，并准备一个能进 iGPU 系统的 U 盘 EFI 备份。不要跳过这一步。
2. 下载上面 `dist/` 的 **runtime** 和 **EFI** 包，先用 `(cd dist && shasum -a 256 -c SHA256SUMS.txt)` 校验；按 docs/02 从合法来源准备 NVIDIA 固件 `fw580`（包内不含）。
3. 解压 runtime 包，运行 `sudo bash scripts/install-runtime.sh`（已含编译好的 NMIntelFB/PG106Accel；想自己编译再用 `patches/` 与 `build-from-source.sh`）。EFI 包用 `sudo bash scripts/install-efi.sh /Volumes/EFI` 或手动部署。
4. 用 `config/config.template.plist` 合并你自己的 OpenCore 配置（**必须重新生成 SMBIOS 序列号**）。
5. 部署、重建 AuxKC、重启，然后运行 `scripts/verify-state.sh` 检查。
6. 如遇任何问题：F12 从 U 盘的安全 iGPU EFI 进入，再按 [docs/03-troubleshooting.md](docs/03-troubleshooting.md) 回退。

**NVIDIA 固件、Apple 系统文件不在仓库里**；`docs/05-sources-and-versions.md` 记录了所有上游来源与版本，`dist/README.md` 说明每个压缩包怎么用。

---

## 性能一句话

**同硬件在 macOS 下，CPU 性能基本与 Windows 持平；GPU 原始 Pascal 算力仍然存在，但显示路径是 Metal-over-Vulkan 合成 + CPU 拷贝 + 每帧约 12–39 ms 的等待（视负载），所以 2D 桌面合成明显慢于 iGPU 直连。DSH Desktop / Electron 有负载时只有 18–25 fps；暂停 Electron 后轻量窗口动画约 40–79 fps（平均约 53，`ram_wait` 12 ms），**仍不能稳定 60**。iGPU 模式下是原生直连、60 顺滑。** 完整数据、为什么会这样、还能怎么接近 60，见 [docs/04-performance.md](docs/04-performance.md)。

---

## 许可与致谢

- 本仓库的本地补丁与文档以 **GPL-3.0-only** 发布，与 `meqinxi-hub/mx350-macos-driver`、`nullmoth/nvidia-macos-driver` 的许可一致。
- 主要上游与所有引用见 [CREDITS.md](CREDITS.md) 与 [docs/05-sources-and-versions.md](docs/05-sources-and-versions.md)。
- **最该感谢的是 [meqinxi-hub](https://github.com/meqinxi-hub/mx350-macos-driver)**（大部分 MX350 驱动的作者）和 **[NullMoth](https://github.com/nullmoth/nvidia-macos-driver)**（NVMTL/NVK 桥、NMIntelFB/PG106Accel 的上游）。也感谢 **Acidanthera、OpenIntelWireless、VoodooI2C、Mesa、LLVM、Khronos** 等项目的作者——没有他们，就没有这个项目。完整名单见 [CREDITS.md](CREDITS.md)。

## 免责声明

本项目是个人 Hackintosh 实验记录，与 Apple、NVIDIA、HONOR 无任何关联，不分发任何受版权保护的专有软件/固件。修改 EFI、kext、内核集合有数据丢失或无法启动的风险。请先备份，自担风险。
