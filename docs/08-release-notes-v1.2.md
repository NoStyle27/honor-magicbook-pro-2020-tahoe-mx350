# MX350 Tahoe v1.2 — 历史版本（有已知睡眠缺陷的记录）

> ⚠️ **不要按 v1.2 安装或复现睡眠修复。** 本页和 v1.2 tag/Release 仅作为历史记录保留。
> 已修复的当前版本是 [v1.3](https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.3)，
> 安装请看仓库根目录的 [README.md](../README.md) 与 [docs/07-two-solutions.md](07-two-solutions.md)。

**方案标注：v1.2 同时包含方案 A（iGPU 主 + MX350 headless）与方案 B（MX350 接管内屏）。**

v1.2 是 2026-12-30 两次打包的版本，阶段成果包括：

- 提出方案 A：iGPU 原生显示 + MX350 headless Metal；
- 将“MX350 接管内屏”降为历史方案 B；
- 记录 iGPU framebuffer、WindowServer allowlist、亮度与 EDID 等修复。

但 v1.2 的睡眠结论有缺陷：它误把“iGPU 原生显示”当成睡眠问题的全部原因，没有移除 MX350
的 `IONDRVFramebuffer`，也没有唤醒后的 MX350 恢复守护。

已由 v1.3 修复的缺陷：

- 缺少 dGPU DeviceProperties 的 `IOName="#display"` + `name="#display"`，导致
  `IONDRVFramebuffer=1`、`AppleClamshellCausesSleep=No`；
- runtime 缺 `com.mx350.dgpu-wake-reset`，以及 `mx350-cpclose`、Metal probe 和
  `PG106Accel` 卸载回退；
- 文档把“某个用户当前不需要”写成项目结论，并把方案 A 与纯 iGPU 的差别、隔空投送（AirDrop）
  等原生体验写得不够清楚。

v1.2 的原始资产（2026-12-30 快照）保留在本 Release；请仅将它们当作历史材料。
当前可下载资产、校验值与完整说明请在 [v1.3 Release](https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.3)。
