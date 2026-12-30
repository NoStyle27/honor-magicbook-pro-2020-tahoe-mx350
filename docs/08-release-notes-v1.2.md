# MX350 Tahoe v1.2 — 两种方案：iGPU 主 + MX350 headless，或 MX350 接管内屏

> **2026-12-31 05:45 更正（v1.2 assets 重新打包）**：补齐了真正的睡眠修复。方案 A 在 MX350 的 DeviceProperties 下同时设置 `IOName="#display"` 和 `name`（data `#display`），移除 dGPU `IONDRVFramebuffer` 后，合盖睡眠与手动睡眠都能正常唤醒到锁屏；`AppleClamshellCausesSleep=Yes`。唤醒后由新 runtime 中的 `com.mx350.dgpu-wake-reset` 自动恢复 MX350（PMU 未 ready 时 `pascalgpuctl reset` + firmware/PMU/NAFLL；ready 时仅恢复 NAFLL）。验证：唤醒后 Intel + MX350 两个 Metal 设备，MX350 compute 校验通过。
>
> **v1.2 更新了 2026-12-30 晚间的重大结论**：**当前推荐方案 A：iGPU 原生驱动继续负责桌面、WindowServer、Liquid Glass；MX350 以 headless Metal 设备的身份待命，由支持多 GPU 的应用显式选择。** 原来的“MX350 接管内屏”改为历史方案 B，不再推荐。

## 方案 A 实测（2026-12-30 23:16）

- `AppleIntelCFLGraphicsFramebuffer 24.0.5` + `AppleIntelKBLGraphics`，Metal 3，1920×1080，体感流畅、玻璃效果恢复
- WindowServer 被 allowlist deny：`NVMTLDriver: denied by list: no device for WindowServer`
- `PG106AccelState = "Metal offered, headless"`、`PG106AccelDisplay = No`、`flips = 0`
- `MTLCopyAllDevices()` = Intel UHD 630（默认）+ `NVIDIA GeForce MX350 (PascalGPU) (NVMTL over ... NVK GP107)`
- 在 MX350 上实际跑通 Metal compute；但同一 kernel 中 MX350 比 iGPU 慢：
  - 8M×16 FMA：iGPU 8.46 ms，MX350 22.31 ms
  - 2M×512 FMA：iGPU 12.78 ms，MX350 46.44 ms
- 结论：它是“不破坏 iGPU 60fps 和稳定性的最优可用解”，但不是通用加速器；不要为用而用

## 关键教训

- 方案 A 中 **iGPU 不能设 `class-code`**。留了旧的 00800500 会让 AppleIntel framebuffer 退出，回退 `IONDRVFramebuffer` 软件合成 → 很卡、玻璃消失。
- 方案 A 中 **WindowServer 必须被 nvmtl-allow deny**。留允许会让它用 headless NVMTL → `CA::OGL::Context::push_surface` 断言、登录后 1 秒回锁屏。
- 方案 B（MX350 接管）有 `pipeline: Vulkan is not up...` 崩溃循环和 `waiting for PG106FB` 启动竞态，保留仅作实验/对照。

## Assets

- `mx350-tahoe-runtime-v1.2.tar.gz` — `/Library/GPUBundles`、已编译 NMIntelFB/PG106Accel、工具、LaunchDaemons、文档
- `mx350-tahoe-efi-v1.2.tar.gz` — 同型号 EFI 与脱敏模板（方案 A / B / safe-igpu）；无个人 SMBIOS
- `mx350-tahoe-source-v1.2.tar.gz` — 源码、补丁、prebuilt、说明
- `mx350-tahoe-all-in-one-v1.2.tar.gz` — CI 合并的**一键包**：runtime + **完整 OpenCore EFI** + docs/config + `README-FIRST.md`（约 133 MB）
- `SHA256SUMS.txt` / `SHA256SUMS-all-in-one.txt` — 校验

**唯一不打包的是 NVIDIA `fw580` 固件（许可原因）；其余 kext、工具、完整 OpenCore 都在这一个 Release 里。**

**不含 NVIDIA 固件**；**不含个人 SMBIOS**。先读仓库的 `AGENTS.md`、`docs/07-two-solutions.md`。麦克风/摄像头仍不可用（用户不要求修）。方案 A 的睡眠/合盖睡眠已恢复正常（`SleepDisabled=0`，sleepguard 已不安装）；必须保留 dGPU `IOName`/`name="#display"` 与 runtime 的 `com.mx350.dgpu-wake-reset`，否则合盖不睡或唤醒后 MX350 不可用。历史方案 B 才需要 `SleepDisabled=1`。
