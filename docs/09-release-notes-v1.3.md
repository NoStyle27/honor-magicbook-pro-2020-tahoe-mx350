# MX350 Tahoe v1.3 — 睡眠唤醒稳定化 + 更准确、面向其他读者的文档

**2027-01-02** 发布。v1.3 是当前推荐版本；[v1.2](https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.2)
只作为**有已知睡眠缺陷的历史记录**保留（它会误导读者认为方案 A 的睡眠已修好）。

## 相对 v1.2 的关键修复

- **真正修复合盖睡眠**：dGPU 的 `IOName="#display"` 和 `name="#display"` 同时写入
  DeviceProperties，使 `IONDRVFramebuffer` 不再挂到 MX350；`AppleClamshellCausesSleep=Yes`，
  `IONDRVFramebuffer=0`。iGPU 显示与亮度路径保持不变。
- **唤醒后恢复 MX350**：新 runtime 的 `com.mx350.dgpu-wake-reset` 在唤醒后：
  - 先尝试 `pascalgpuctl reset`；
  - reset busy 时用 `mx350-cpclose` 关闭活跃 NVK 会话；
  - cp-close 也 busy 时卸载并重载 `PG106Accel`；
  - reset 后运行 `mx350-prepare-vulkan`、Metal probe（`listmetal`）、`nafll-init` 和锁频。
- **验证**：2027-01-02 完成 7 轮睡眠/唤醒测试；其中 04:05:40、04:08:49、04:11:17 连续三次
  合盖唤醒自动恢复。通过标准为 `PS-pmu580-ready=Yes`、`PS-nafll-lut-ready=Yes`、
  `IONDRVFramebuffer=0`、Metal 两设备且 MX350 compute 校验通过。完整过程见
  [docs/07-two-solutions.md](07-two-solutions.md)。
- **文档**：面向其他有同样需求的读者改写；麦克风/摄像头改记为**本项目尚未修复的已知缺陷**，
  不再写成“用户不需要”；将方案 A 与纯 iGPU 基线逐项对比，补上隔空投送（AirDrop）与原生体验；
  时间记录统一带完整日期。

## 方案 A 是什么

iGPU 原生负责内屏、WindowServer 和 Liquid Glass；MX350 是额外可被应用枚举的 headless Metal
设备。它**不是**自动 offload：默认 Metal 设备仍是 Intel，简单 Metal 计算中 MX350 仍慢于 iGPU。

与纯 iGPU 基线相比：桌面/动画/隔空投送/输入体验相同，额外只多了一个可选 MX350 Metal 设备；
如果需要稳定桌面和睡眠、不会显式选择 MX350，纯 iGPU 基线更简单（见
[docs/07-two-solutions.md](07-two-solutions.md) 的逐项对比）。

## Assets

- `mx350-tahoe-runtime-v1.3.tar.gz` — runtime（含 `mx350-cpclose`、`listmetal`、唤醒守护）
- `mx350-tahoe-efi-v1.3.tar.gz` — 同型号 OpenCore EFI 与脱敏模板
- `mx350-tahoe-source-v1.3.tar.gz` — 源码、补丁、prebuilt、文档
- `mx350-tahoe-all-in-one-v1.3.tar.gz` — CI 合并的 runtime + EFI 一键包
- `SHA256SUMS.txt` / `SHA256SUMS-all-in-one.txt`

**不含 NVIDIA `fw580` 固件，也不含个人 SMBIOS。** 请从合法来源自行准备固件，
并用 GenSMBIOS 生成自己的序列号。内建麦克风/摄像头不可用是已知缺陷，欢迎贡献修复。
