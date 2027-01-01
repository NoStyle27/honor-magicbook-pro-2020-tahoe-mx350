# AGENTS.md — 把这份仓库交给 AI Agent 时的入口

> **推荐用法**：把本仓库 URL 塞给你使用的 coding agent，让它先读本文件，再读 `README.md`、`docs/02-install-guide.md` 和你自己的机器信息。  
> 这不是“双击安装”的发行版：它会改 macOS 内核集合、`/Library/Extensions`、EFI。没有 iGPU 安全 U 盘回退时，**停止**。
>
> **2027-01-02 04:20 起：当前推荐方案 A（iGPU 主 + MX350 headless）。先读 `docs/07-two-solutions.md`，不要默认用方案 B。**

## 给用户复制的一句话

```text
请先读 https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/blob/main/AGENTS.md
和 docs/02-install-guide.md。机器是 HONOR MagicBook Pro 2020 HBB-WX9，
i5-10210U / MX350 / 16.1" 1920x1080 / macOS 26.7.3 25G342。
请先运行 scripts/preflight.sh，确认有 iGPU 安全 U 盘 EFI 后，按仓库脚本帮我安装。
麦克风/摄像头是已知缺陷；方案 A 不要装 sleepguard，不要拿我的 SMBIOS 上传。
```

## 你必须先确认的硬条件（全部满足才继续）

1. **硬件精准同型号**：HONOR MagicBook Pro 2020 `HBB-WX9`，i5-10210U，NVIDIA MX350 `10de:1c94`，
   **1920×1080 16.1″ eDP**。不要用在其它屏/其它显卡的机器上复刻 EDID、屏幕尺寸或 boot-args。
2. **macOS 26.7.3 (25G342)**。其它版本可能改 ABI；只验证过此版本。
3. **有一个可用的 iGPU 安全 U 盘 EFI**（`-wegnoegpu -nmintelfboff`、`SSDT-Disable-DGPU=True`、不加载 PascalGPU）。
   若没有：先停止，不要开始安装。
4. **备份**：`/Library/Extensions`、`/Library/GPUBundles`、`/Library/KernelCollections/AuxiliaryKernelExtensions.kc`、`EFI/OC`。
5. 需要 `sudo`；确认后每一步都要检查返回码，**不要**用 `set -e` 掩盖半途失败后继续。

先运行只读的 `bash scripts/preflight.sh`。它 FAIL 就停止并解释，不要硬来。`bash scripts/verify-state.sh` 只在已经装好时用来检查终态。

## 安装路径（一个 agent 的执行顺序）

1. **下载并校验** `dist/` 下的三个归档（见 `agent-manifest.json` / `dist/SHA256SUMS.txt`）：
   - `mx350-tahoe-runtime-v1.2.tar.gz` — `/Library/GPUBundles`、NMIntelFB/PG106Accel、`/usr/local` 工具、LaunchDaemons
   - `mx350-tahoe-efi-v1.2.tar.gz` — `EFI/`（已删除个人 SMBIOS 配置，只有模板）
   - `mx350-tahoe-source-v1.2.tar.gz` — 源码快照（GitHub 本身也有 tarball/zip）
   用 `shasum -a 256` 对照 `dist/SHA256SUMS.txt`；校验失败不要解压。
2. **NVIDIA 固件不在分发包里**（许可）。按 `docs/02-install-guide.md` 与上游说明，用户自行提供
   `linux-firmware` / NVIDIA 580.196.11 的 `fw580` 到 `/usr/local/share/pascalgpu/fw580`。
   没有它，MX350 初始化会失败；**不能**编造或随便复制固件。
3. 分别解压 runtime / EFI 到临时目录，执行：
   - `sudo bash scripts/install-runtime.sh`（重建 AuxKC）
   - `sudo bash scripts/install-efi.sh /Volumes/EFI`（复制 EFI 文件，**不动**你现有的 `config.plist`）
4. **选方案并配置 OpenCore**（先读 docs/07）：
   - **方案 A（当前推荐）**：`config/config.igpu-primary.template.plist` + `config/nvmtl-allow.igpu-primary.txt`
     → `/Library/GPUBundles/nvmtl-allow.txt`，boot-args 见 `config/boot-args.igpu-primary.txt`
     （`-ppost pga_pcie3=1 pg106accel_display=0 -nmintelfboff`，**没有** pga_panel/pga_stage）。
     **必须删掉 iGPU 的 `class-code`**（否则 AppleIntel framebuffer 不 keep attach → 软件合成、玻璃消失）；
     移除 iGPU `disable-external-gpu`、不要 `-wegnoegpu`；`SSDT-Disable-DGPU=false`、PascalGPU=true。
     **必须保留 dGPU 的 DeviceProperties**：`PciRoot(0x0)/Pci(0x1c,0x4)/Pci(0x0,0x0)` 下同时设 `IOName="#display"`（string）和 `name`（data `#display`）。这是移除 dGPU `IONDRVFramebuffer`、恢复合盖睡眠的关键；只改 `IOName` 无效。不要 Block `IONDRVSupport`（AppleBacklightExpert 依赖它）。
   - **方案 B（历史）**：`config/config.template.plist` + `config/nvmtl-allow.txt`；需要 `pga_panel=1 pga_stage=3`、iGPU class-code 00800500。不要与 A 的配置文件混用。
   两个方案的 `PlatformInfo → Generic` 的 `SystemSerialNumber / MLB / SystemUUID / ROM` 都必须用 GenSMBIOS 重新生成；`SystemProductName = MacBookPro16,1`；改完 `ocvalidate`。
5. 重启前读一遍 `docs/03-troubleshooting.md`。重启后：
   - `bash scripts/verify-state.sh`
   - `kmutil showloaded | grep -E 'AppleIntelCFLGraphicsFramebuffer|PG106Accel'` 应都在
   - 方案 A：`PG106AccelState = "Metal offered, headless"`、`PG106AccelDisplay = No`、`flips = 0`；
     方案 B：`PG106AccelDisplay = Yes`、flips 增长
   - `sysctl -n debug.nmintelfb_ram` 应为 `3`；方案 A 的 `pmset -g | grep SleepDisabled` 应为 `0`（睡眠正常；只有方案 B 才为 1）
   - 方案 A 睡眠：`ioclasscount | grep IONDRVFramebuffer` = 0；`ioreg -r -k AppleClamshellState -d 1 | grep AppleClamshellCausesSleep` = Yes；`launchctl print system/com.mx350.dgpu-wake-reset` 显示 running。
   - 唤醒后 MX350：`ioreg -r -c PascalGPU -d 1 -w0 | grep PS-pmu580-ready` 应为 Yes；`MTLCopyAllDevices()` 返回 Intel + NVIDIA MX350。若只剩 Intel，检查 `/var/log/mx350-dgpu-wake-reset.log`。
6. 若任何一步失败：按 docs/03 用 U 盘 iGPU EFI 启动 → 恢复备份 → 从 iGPU 进入并汇报现场。
   **不要**反复试错重启；方案 A 睡眠已正常，只有方案 B 才需要防睡眠。

## 不要做（hard rules）

- **不要**把麦克风、摄像头写成正常：它们是本项目已确认但尚未修复的缺陷（设备可枚举，采集不工作）。欢迎有能力的贡献者修复；不要把缺陷说成无关紧要或不在支持范围内。
- **方案 A 睡眠已正常：保持 `SleepDisabled=0`，不要安装/加载 `com.mx350.sleepguard`。** 但必须保留 dGPU DeviceProperties 的 `IOName`/`name` = `#display` 和 `com.mx350.dgpu-wake-reset` 守护；否则 `IONDRVFramebuffer=1`、合盖不睡，或唤醒后 MX350 不在 Metal 设备列表中。不要用 `Block IONDRVSupport` 代替此修复。方案 B 历史上有 S3 唤醒黑屏/panic，才用 `config/optional-solution-b/com.mx350.sleepguard.plist` 并保持 `SleepDisabled=1`。
- **不要**把 SIP (csr-active-config=0x0A43)、SMBIOS 序列号、个人 `config.plist` 上传到仓库/issue。
- **不要**把 NVIDIA 固件、Apple 系统二进制或未知来源的 EFI 加进仓库。
- **不要把方案 B 的“能到 60 fps”当保证**：实测 18–25 fps（有 DSH/Electron 负载）；方案 A 是 iGPU 原生桌面，保持 60。`docs/04-performance.md` 是口径。
- **不要**用 `renice`/nice 或 `debug.nmintelfb_ram=2` 当加速：已试过无益，保持 `debug.nmintelfb_ram=3`。
- **方案 A 不要给 iGPU 设 `class-code`；`nvmtl-allow` 必须 deny `WindowServer`（以及 Dock/SystemUIServer/iconservicesagent 等系统 UI），否则 WindowServer 用 headless NVMTL 会崩。**
- **不要**覆盖用户 SMBIOS；不要替用户提交私密数据。

## 判定“成功”的事实（不要再凭感觉）

| 检查 | 期望 |
|---|---|
| `sw_vers` | 26.7.3 / 25G342 |
| `kmutil showloaded | grep NMIntelFB` | 0.2.8，UUID `58BF6ABA-BD95-34FD-8006-ADBF1BDDF829` |
| `kmutil showloaded | grep PG106Accel` | 0.3.3，UUID `8175832A-8557-30E7-8AAF-E42AE0A19822` |
| `kmutil showloaded | grep -i pascalgpu` | 0.46.3-v7.1.3，UUID `F38F3252-D7E0-37E5-ABAF-64A59330FDEB` |
| `PG106AccelDisplay` / State | **方案 A：No + `Metal offered, headless` + flips 0**；方案 B：Yes + flips 增长 |
| iGPU framebuffer | 方案 A 必须有 `AppleIntelCFLGraphicsFramebuffer`（不是 `IONDRVFramebuffer` 软件）；Metal 设备 2 个，默认是 Intel |
| `debug.nmintelfb_ram` | 3 |
| EDID/尺寸 | 16.1″ (356×200 mm)；eDP 128B EDID |
| brightness-probe | 100；`GetUserBrightness` 无 fail |
| 睡眠 | 方案 A：`SleepDisabled=0`、`IONDRVFramebuffer=0`、`AppleClamshellCausesSleep=Yes`、`com.mx350.dgpu-wake-reset` running（不要 sleepguard）；方案 B：`SleepDisabled=1` + sleepguard |
| 麦克风/摄像头 | **不可用**（本项目已知缺陷，尚未修复） |

## 入口文件

- `README.md` — 总览与下载入口
- `docs/01-system-overview.md` — 硬件/版本、已验证与未验证、boot-args、DeviceProperties
- `docs/02-install-guide.md` — 安装手册（含方案 B 历史细节）
- `docs/07-two-solutions.md` — ⭐ 方案 A/B 对比、切换、真实基准（先看）
- `docs/03-troubleshooting.md` — 排错 + U 盘 iGPU 回退
- `docs/04-performance.md` — fps 实测、为什么会掉帧、60fps 的极限
- `docs/05-sources-and-versions.md` / `CREDITS.md` — 上游、版本、作者（必须尊重）
- `agent-manifest.json` — 机器可读目标、文件校验值、验收条件
- `llms.txt` — 文档索引
- `patches/source/mx350-dgpu-wake-reset/` — 睡眠/唤醒后 MX350 自动恢复守护源码、脚本、plist 与说明
- `dist/` — 可直接下载的运行时分发包/EFI 包/源码包

## 给后续 Agent 的协作要求

- 先给用户一份简短的“硬件匹配 / 备份状态 / 需要什么缺失”的确认，再改系统。
- 所有改动都可回退：先备份，记录原值（`pmset -g`, `nvram boot-args`, `kmutil showloaded`）。
- 每次修改后重新读事实（`ioreg` / `kmutil` / `pmset`），不要只凭命令返回 0 就宣布成功。
- 不要把 `docs/` 中的 `gammaN` 当成上游版本号；`gamma10` 是本地补丁编号。
- 有不清楚的地方就停下问用户，不要猜序列号、EFI 路径或权限。
