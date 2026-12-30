# MX350 Tahoe v1.2 — 一文件部署包（runtime + 完整 OpenCore EFI）

这个压缩包把 **运行时分发（kext/GPU bundles/工具）** 和 **完整 OpenCore EFI** 合在同一个文件里；解压后得到：

```text
mx350-tahoe-runtime-v1.2/    GPUBundles、NMIntelFB/PG106Accel、/usr/local 工具、LaunchDaemons、docs、config、scripts
mx350-tahoe-efi-v1.2/        完整 EFI：EFI/BOOT、EFI/OC/{ACPI,Drivers,Kexts,Resources,Tools,OpenCore.efi} + 脱敏 config 模板
```

## 最短路径（已装好 macOS 的 iGPU 基线）

1. 先确认有一份可启动的 **iGPU 安全 U 盘 EFI**，并做 EFI/runtime 备份。
2. 把 `fw580` 放到 `/usr/local/share/pascalgpu/fw580`（**NVIDIA 固件不随包分发**，必须按 docs/02 从合法来源自行准备）。
3. 解压后按顺序：

```bash
cd mx350-tahoe-runtime-v1.2
bash scripts/preflight.sh
sudo bash scripts/install-runtime.sh
cd ../mx350-tahoe-efi-v1.2
sudo bash scripts/install-efi.sh /Volumes/EFI
```

4. 打开 `docs/07-two-solutions.md`，当前推荐 **方案 A**：用 `config.igpu-primary.template.plist` 合并自己的 SMBIOS（**不要给 iGPU 设 class-code**，并保留 dGPU 的 `IOName`/`name="#display"`），把 `config/nvmtl-allow.igpu-primary.txt` 放到 `/Library/GPUBundles/nvmtl-allow.txt`，boot-args 用 `config/boot-args.igpu-primary.txt`。改完 `ocvalidate` 后重启。
5. 重启后运行 `bash scripts/verify-state.sh`。方案 A 期望：WindowServer 走 iGPU、`PG106AccelState="Metal offered, headless"`、`PG106AccelDisplay=No`、flips=0、玻璃正常、`IONDRVFramebuffer=0`、`AppleClamshellCausesSleep=Yes`，并且 `com.mx350.dgpu-wake-reset` 为 running。睡眠唤醒后它会自动恢复 MX350；不要安装 sleepguard。

## 注意

- 完整 OpenCore 在 `mx350-tahoe-efi-v1.2/EFI/`；**个人 SMBIOS 与 NVIDIA 固件都不在包内**（前者隐私、后者许可）。
- 不要混用方案 A/B 的 config 与 allowlist；A 的 iGPU `class-code` 必须删掉、`WindowServer` 必须被 allowlist deny。
- 详细说明、切换与实测见仓库 `docs/07-two-solutions.md`、`docs/02-install-guide.md`。
