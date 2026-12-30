# dist/ — 可直接下载的打包

这个目录里的文件就是**不用自己拼上游**的下载包。

**推荐从 GitHub Release v1.2 下载（含 CI 合并的 `mx350-tahoe-all-in-one-v1.2.tar.gz` 单文件一键包，约 130 MB）：<https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.2>**（内容与这里的 dist 文件相同）。

| 文件 | 大小 | 说明 |
|---|---:|---|
| [`mx350-tahoe-runtime-v1.2.tar.gz`](mx350-tahoe-runtime-v1.2.tar.gz) | 约 60 MB | 已编译 NMIntelFB 0.2.8 + PG106Accel 0.3.3、`/Library/GPUBundles`（NVMTLDriver + nvmtl）、`/usr/local` 工具、LaunchDaemon、文档/脚本 |
| [`mx350-tahoe-efi-v1.2.tar.gz`](mx350-tahoe-efi-v1.2.tar.gz) | 约 73 MB | 同型号 EFI：ACPI / Drivers / Kexts / Resources / Tools / OpenCore.efi + 已脱敏 config 模板；**不含个人 SMBIOS** |
| [`mx350-tahoe-source-v1.2.tar.gz`](mx350-tahoe-source-v1.2.tar.gz) | 约 0.4 MB | 源码、补丁、prebuilt、文档的完整快照（`.git`/`dist` 除外） |
| [`SHA256SUMS.txt`](SHA256SUMS.txt) | — | 校验清单 |

**先校验再解压：**

```bash
shasum -a 256 -c SHA256SUMS.txt
```

## 每个包里面是什么

- **runtime**：`Library/GPUBundles/{NVMTLDriver.bundle,nvmtl,nvrm610.conf,nvmtl-allow.txt}`、
  `Library/Extensions/{NMIntelFB.kext,PG106Accel.kext}`、`usr/local/bin`（pmu580ctl 等）、
  `usr/local/sbin`（pmu580-nafll / prepare-vulkan / ram-scanout / boot-brightness / lockwallpaper-guard / dgpu-wake-reset）、
  `Library/LaunchDaemons` 的 6 个 plist（含 `com.mx350.dgpu-wake-reset`；**不含** governor 自启）、`scripts/preflight.sh`、
  `scripts/install-runtime.sh` 以及完整中文 docs。
- **EFI**：`EFI/BOOT`、`EFI/OC/{ACPI,Drivers,Kexts,Resources,Tools,OpenCore.efi}`。
  `EFI/OC/config.igpu-primary.template.plist`（方案 A）、`config.template.plist`（方案 B 历史）、`config.safe-igpu.template.plist`（回退）都是**占位符模板**，
  `PlatformInfo → Generic` 里的 `SystemSerialNumber / MLB / SystemUUID / ROM` 必须用 GenSMBIOS 重新生成。
- 两份包中都有 `README.md`、`AGENTS.md`、`llms.txt`、`config/`、`docs/`、`LICENSE`、
  `THIRD_PARTY_LICENSES.md`、`CREDITS.md` 与脚本。

## 安装（同型号；先读 AGENTS.md）

```bash
# 0. 先确认有 iGPU 安全 U 盘 EFI；备份 EFI 与 /Library 相关目录
bash mx350-tahoe-runtime-v1.2/scripts/preflight.sh
sudo bash mx350-tahoe-runtime-v1.2/scripts/install-runtime.sh
sudo bash mx350-tahoe-efi-v1.2/scripts/install-efi.sh /Volumes/EFI
# 审核并编辑 EFI/OC/config.plist（用你自己的 SMBIOS），然后 ocvalidate
```

方案 A 的配置模板包含 dGPU `IOName`/`name="#display"` spoof；不要在合并 SMBIOS 时丢失。睡眠唤醒后 MX350 的自动恢复由 `com.mx350.dgpu-wake-reset` 完成，不要安装 sleepguard。

**不含**：NVIDIA 固件（fw580）、Apple 系统文件、任何人的 SMBIOS 序列号、个人 config.plist。
固件必须按 docs/02 从合法的 NVIDIA 580.196.11 / linux-firmware 获取；没有它 MX350 不会工作。
不要把 `dist/` 的大文件塞进 issue；修改请走 PR/分支。

完整安装、回退与性能限制：
[`../AGENTS.md`](../AGENTS.md)、[`../docs/02-install-guide.md`](../docs/02-install-guide.md)、
[`../docs/03-troubleshooting.md`](../docs/03-troubleshooting.md)、[`../docs/04-performance.md`](../docs/04-performance.md)。

**License**：GPL-3.0-only。上游作者与许可见 `CREDITS.md`、`LICENSE`、`THIRD_PARTY_LICENSES.md`。
