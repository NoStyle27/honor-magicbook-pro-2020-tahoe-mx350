# AGENTS.md — 把这份仓库交给 AI Agent 时的入口

> **推荐用法**：把本仓库 URL 塞给你使用的 coding agent，让它先读本文件，再读 `README.md`、`docs/02-install-guide.md` 和你自己的机器信息。  
> 这不是“双击安装”的发行版：它会改 macOS 内核集合、`/Library/Extensions`、EFI。没有 iGPU 安全 U 盘回退时，**停止**。

## 给用户复制的一句话

```text
请先读 https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/blob/main/AGENTS.md
和 docs/02-install-guide.md。机器是 HONOR MagicBook Pro 2020 HBB-WX9，
i5-10210U / MX350 / 16.1" 1920x1080 / macOS 26.7.3 25G342。
请先运行 scripts/preflight.sh，确认有 iGPU 安全 U 盘 EFI 后，按仓库脚本帮我安装。
不要修麦克风/摄像头，不要启用睡眠，不要拿我的 SMBIOS 上传。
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
   - `mx350-tahoe-runtime-v1.0.tar.gz` — `/Library/GPUBundles`、NMIntelFB/PG106Accel、`/usr/local` 工具、LaunchDaemons
   - `mx350-tahoe-efi-v1.0.tar.gz` — `EFI/`（已删除个人 SMBIOS 配置，只有模板）
   - `mx350-tahoe-source-v1.0.tar.gz` — 源码快照（GitHub 本身也有 tarball/zip）
   用 `shasum -a 256` 对照 `dist/SHA256SUMS.txt`；校验失败不要解压。
2. **NVIDIA 固件不在分发包里**（许可）。按 `docs/02-install-guide.md` 与上游说明，用户自行提供
   `linux-firmware` / NVIDIA 580.196.11 的 `fw580` 到 `/usr/local/share/pascalgpu/fw580`。
   没有它，MX350 初始化会失败；**不能**编造或随便复制固件。
3. 分别解压 runtime / EFI 到临时目录，执行：
   - `sudo bash scripts/install-runtime.sh`（重建 AuxKC）
   - `sudo bash scripts/install-efi.sh /Volumes/EFI`（复制 EFI 文件，**不动**你现有的 `config.plist`）
4. **配置 OpenCore**：用 `config/config.template.plist` 和 `config/config.safe-igpu.template.plist`；
   `PlatformInfo → Generic` 的 `SystemSerialNumber / MLB / SystemUUID / ROM` 必须用 GenSMBIOS **重新生成**；
   `SystemProductName = MacBookPro16,1`。复制模板不能直接套用。`SSDT-Disable-DGPU.aml` 必须为 false，
   `Kernel → Add → PascalGPU.kext` 必须为 true。改完 `ocvalidate`。
5. 重启前读一遍 `docs/03-troubleshooting.md` 的回退路径。重启后：
   - `bash scripts/verify-state.sh`
   - `kmutil showloaded | grep -E 'NMIntelFB|PG106Accel'` 应为 UUID `58BF6ABA…` / `8175832A…`
   - `ioreg -r -c PG106Accel -d 1 -w0 | grep PG106AccelDisplay` 应为 `Yes`
   - `sysctl -n debug.nmintelfb_ram` 应为 `3`；`pmset -g | grep SleepDisabled` 应为 `1`
6. 若任何一步失败：按 docs/03 用 U 盘 iGPU EFI 启动 → 恢复备份 → 从 iGPU 进入并汇报现场。
   **不要**反复试错重启，不要启用睡眠。

## 不要做（hard rules）

- **不要**修麦克风、摄像头（已确认不可用，用户明确不需要）。README/docs 已如实标注，不要把它改回“正常”。
- **不要**打开 S3 睡眠/合盖睡眠，不要关掉 `sleepguard`，不要让 `SleepDisabled` 变回 0。当前会黑屏/panic。
- **不要**把 `SleepDisabled`、SIP (csr-active-config=0x0A43)、SMBIOS 序列号、个人 `config.plist` 上传到仓库/issue。
- **不要**把 NVIDIA 固件、Apple 系统二进制或未知来源的 EFI 加进仓库。
- **不要**把“能到 60 fps”当保证：实测 18–25 fps（有 DSH/Electron 负载），暂停 Electron 的轻量动画平均约 53，
  iGPU 直连才是 60。`docs/04-performance.md` 是口径。
- **不要**用 `renice`/nice 或 `debug.nmintelfb_ram=2` 当加速：已试过无益，保持 `debug.nmintelfb_ram=3`。
- **不要**覆盖用户 SMBIOS；不要替用户提交私密数据。

## 判定“成功”的事实（不要再凭感觉）

| 检查 | 期望 |
|---|---|
| `sw_vers` | 26.7.3 / 25G342 |
| `kmutil showloaded | grep NMIntelFB` | 0.2.8，UUID `58BF6ABA-BD95-34FD-8006-ADBF1BDDF829` |
| `kmutil showloaded | grep PG106Accel` | 0.3.3，UUID `8175832A-8557-30E7-8AAF-E42AE0A19822` |
| `kmutil showloaded | grep -i pascalgpu` | 0.46.3-v7.1.3，UUID `F38F3252-D7E0-37E5-ABAF-64A59330FDEB` |
| `PG106AccelDisplay` | Yes；flips 增长；dropped/timeout 0；`PS-nv-fault-count=0` |
| `debug.nmintelfb_ram` | 3 |
| EDID/尺寸 | 16.1″ (356×200 mm)；eDP 128B EDID |
| brightness-probe | 100；`GetUserBrightness` 无 fail |
| 睡眠 | `SleepDisabled=1` (未解决，别修) |
| 麦克风/摄像头 | **不可用**（用户不要求修） |

## 入口文件

- `README.md` — 总览与下载入口
- `docs/01-system-overview.md` — 硬件/版本、已验证与未验证、boot-args、DeviceProperties
- `docs/02-install-guide.md` — 安装手册（按它来）
- `docs/03-troubleshooting.md` — 排错 + U 盘 iGPU 回退
- `docs/04-performance.md` — fps 实测、为什么会掉帧、60fps 的极限
- `docs/05-sources-and-versions.md` / `CREDITS.md` — 上游、版本、作者（必须尊重）
- `agent-manifest.json` — 机器可读目标、文件校验值、验收条件
- `llms.txt` — 文档索引
- `dist/` — 可直接下载的运行时分发包/EFI 包/源码包

## 给后续 Agent 的协作要求

- 先给用户一份简短的“硬件匹配 / 备份状态 / 需要什么缺失”的确认，再改系统。
- 所有改动都可回退：先备份，记录原值（`pmset -g`, `nvram boot-args`, `kmutil showloaded`）。
- 每次修改后重新读事实（`ioreg` / `kmutil` / `pmset`），不要只凭命令返回 0 就宣布成功。
- 不要把 `docs/` 中的 `gammaN` 当成上游版本号；`gamma10` 是本地补丁编号。
- 有不清楚的地方就停下问用户，不要猜序列号、EFI 路径或权限。
