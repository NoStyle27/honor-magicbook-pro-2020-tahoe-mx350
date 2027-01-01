# 06 · 补丁历程（为什么是现在这一套）

本地 `gammaN` 只是这台机器的内部迭代编号，不是上游版本号。最终 NMIntelFB 是 **gamma9**（仍报 0.2.8）、PG106Accel 是 **gamma10**（仍报 0.3.3）。

## 起点：iGPU → MX350 的第一个可用栈

- 系统：macOS 26.7.3 25G342，OpenCore 1.0.8，SMBIOS MacBookPro16,1，iGPU 先按标准 OpenCore iGPU 配置跑通。
- 按上游 v7.1.3 换入 `PascalGPU 0.46.3`，`NMIntelFB 0.2.8`、`PG106Accel 0.3.3` 放 `/Library/Extensions` 走 AuxKC。`SSDT-Disable-DGPU` 关闭、`class-code=00800500`、boot-args 加 `-ppost pga_panel=1 pga_stage=3 pga_pcie3=1`。
- 起初配对竞态/AGDC 迟到，桌面只有 iGPU 回退或黑屏。**PG106Accel pgafix** 加了 `pgaKif INFO` 的上下文放行、`pairLocked` 失败不永久 decided（最多重试 50 次）、诊断属性，配对稳定成功。最终 PG106Accel Display=Yes，flips 增长。

## 锁屏色偏的一长串排查（重要的弯路）

1. **gamma-scale**（NullMoth #413）：`GetThermalCompensationAttributes ... can't get framebuffer red gamma scaling factor`。
   - gamma1–4：在 `getAttribute/getAttributeForConnection` 应答 frame 级 `gslr/gslg/gslb` 和连接级 `rgsc/ggsc/bgsc`。
   - 连接级是 **3-word 协议**：`value[0]=scale`，`value[1]=0`，`value[2]=0x10000`。早先只写 value[0]，`rgsc/ggsc/bgsc` 被污染成 `0xFFFFFFFFAAAAAAAA`。gamma4 修成 3-word 并把 set 转给基类。
   - 结果：`ioreg` 恢复 `65536/0/65536`，**但锁屏颜色仍不对**。`GetThermalCompensationAttributes` 的 6 条报错也仍在。说明它不是最终主因。
2. **亮度探针**：CoreDisplay 的 `GetUserBrightness` 写 `linear-brightness-probe`。
   - gamma5 让两个 probe 键出现；但错误码从 `e00002c7` 变成 `e00002bc`。读 IOGraphics `IODisplay.cpp` 后发现 `doIntegerSet` 收到的 `params` 只是**该参数的子字典**，而 gamma5 在子字典里找另一个 probe → 找不到 → 返回 kIOReturnError。
   - gamma6 保存完整的 `fParameters` 并在它上面 `IODisplay::setParameter`，镜像 probe，错误消失（`GetUserBrightness` 0 次），probe=100。**这是真修复，但不是色偏原因。**
3. **4K 壁纸快照 + MPS Lanczos**：
   - 登录窗/锁屏的壁纸快照 `/var/db/Wallpapers/<UUID>/Wallpaper.png` 是 3840×2160，缩到 1920×1080 时触发 MPS `lanczosVerticalScale`；NVMTL 报 `imageblock cell coordinate is not a linear function…`。
   - 把它降成 1920×1080 并用 `lockwallpaper-guard` 守护，确实消掉了这些报错、也消除了锁屏的极端的色阶/抽动；**但还是没有解决最终色偏**。
4. **Aerial 动态壁纸抽动**：
   - wallpaper Store `Index.plist` 里 `Desktop` 改为静态图还不够；`Idle`（锁屏/屏保）仍是 `com.apple.wallpaper.choice.aerials`，所以锁屏时视频还在动。
   - 把 7 处 `Idle.Content` 全部改成 `choice.image` 后，锁屏 20 秒截图完全静止（前后 mean RGB 一致、帧间差异极小）。这一步治“抽动”，不治颜色。
5. **EDID / 屏幕尺寸**（gamma7、9）：
   - 系统信息 30.5″ 的根因（NullMoth #199）：`getInformationForDisplayMode()` 没有填 `IODisplayModeInformation.imageWidth/imageHeight` (0)，CoreGraphics 用 `bounds × 25.4/72` 估算。填 356×200 mm → 16.1″。
   - 之前 `buildEdpEdid()` 里的物理尺寸是 29×18 cm 占位值（13.3″ 16:10）。改成 36×20 cm / 356×200 mm。
   - gamma7 放行 `kConnectionSupportsLLDDCSense/HLDDCSense`，但 `IODisplay::readFramebufferEDID()` 是用 `value=NULL` 调 `kConnectionSupportsHLDDCSense` 的，被顶部 `if (!value) return badArgument` 拦截。gamma9 仅在 `value==NULL` 且是 DDC sense 两个 attr 时放行，**`eDP: synthesized 128B EDID` 终于出现**。
6. **gamma8（错误方向，保留无害）**：以为问题在“accelerator display pipe 激活后 gamma 通过无 plane 的 transaction 下发”，于是把 `performTransaction` 中 `getPlaneIOSurface(0,0)==nullptr` 的路径从 `return success` 改为调用基类 `IOAccelDisplayPipe::performTransaction()`。但重启后 **`plane-less transaction` 日志 0 次、`gamma-table` 0 次**——根本没有这类事务来到。所以它不是解药。保留是因为“不吞掉”本身仍符合语义，但不要指望它解决色偏。
7. **★ gamma10（真正命中）**：
   - 关键事实：Tahoe **只把登录窗/锁屏** 合成成 `l10r`（ARGB2101010：alpha31-30、R29-20、G19-10、B9-0）；登录后普通窗口是 BGRA 8 位。屏幕保护程序是已登录会话内的普通程序，也是 BGRA。
   - 上游 `PG106Accel` 的 `pgaCpuCopy()` 在 `fmt == 0x6c313072 ('l10r')` 分支使用 `PgaXr10Lut`：`t[i] = clamp(i-384, 0, 510) >> 1`。这是一条 **扩展范围（XR）曲线**，对普通 ARGB2101010 是错的：
     - 10-bit 0..384 → 0；512 → 64（正确 128）；894 → 255（正确 223）。
     - 即暗部压黑、对比度拉高、颜色过饱和。
   - NullMoth `nv_iop_pixel.h` 的 `nv_iop_l10r_to_x8r8g8b8()` 是正确的 top-8 位公式：
     `0xff000000 | ((v>>6)&0x00ff0000) | ((v>>4)&0x0000ff00) | ((v>>2)&0x000000ff)`。
   - 把 l10r 分支（双像素循环和尾部单像素）全换成这个公式，删掉 XR10 LUT。**重启后锁屏颜色成功恢复正常**（实测确认）。这一条就是最终答案。
   - 注：`0x5231306b`、`0x77333072` 的另外两个 10 位格式分支没有改动（本机锁屏不使用它们）。

## 其它本地修正（非色偏）

- 锁屏/亮度：`linear-brightness-probe` 的镜像写；`NMIntelFBBacklight` 的 `fParameters` 持有完整字典。
- 睡眠：曾验证 S3 唤醒 - iGPU 显示寄存器全被清零 → WindowServer 重建显示失败 → watchdog panic（`/Library/Logs/DiagnosticReports/Kernel-2026-12-30-150713.panic`）。所以保持 **SleepDisabled=1** + `com.mx350.sleepguard`。
- `mx350-governor` 保持 disabled；`PS-mclk-mhz=2502` 固定；当前 Vcore 800mV。
- 性能：见 docs/04。最大瓶颈是 `ram_wait` 28–31 ms + 3.3 ms CPU 拷贝，不是频率。

## 结果

- 实测确认锁屏颜色正确。
- 系统信息屏幕尺寸正确 16.1″（实测确认）。
- 1080p 桌面 22–25 fps（DSH Desktop/Electron 有负载时；暂停 Electron 后轻量 CA 动画平均 ~53 fps），无丢帧，无 GPU fault，GPU 温度 62℃。


## 2026-12-30 22:30–23:16 · 方案 A：iGPU 主渲染 + MX350 headless Metal

- 在 iGPU 安全基线上验证“dGPU 只做离屏 Metal”：
  - 保留 `AppleIntelCFLGraphicsFramebuffer`；移除 iGPU `class-code` 和 `disable-external-gpu`，去掉 `-wegnoegpu`，启用 `PascalGPU.kext`，跳开 `SSDT-Disable-DGPU`；
  - boot-args 用 `-ppost pga_pcie3=1 pg106accel_display=0 -nmintelfboff`，去掉 `pga_panel=1 pga_stage=3`；
  - allowlist 必须 deny `WindowServer` 以及 `Dock`/`SystemUIServer`/`iconservicesagent` 等系统 UI。
- **失败教训 1**：allowlist 仍允许 WindowServer → headless NVMTL 设备被它选走，登录后 (lockscreen) 元素缺失，`CA::OGL::Context::push_surface` SIGABRT 崩溃循环；必须 deny WindowServer。
- **失败教训 2**：照抄方案 B 的 iGPU `class-code` → `AppleIntelCFLGraphicsFramebuffer` 没 keep attach，只剩 `IONDRVFramebuffer`/无 Metal，WindowServer 120% CPU、玻璃消失。删掉 `class-code` 后恢复。
- 成功状态：`PG106AccelState="Metal offered, headless"`、`PG106AccelDisplay=No`、`flips=0`；2 个 Metal 设备，默认 Intel；WindowServer 日志 `denied by list: no device for WindowServer`；桌面顺滑、Liquid Glass 回来。
- MX350 的 Metal 计算正确但慢于 iGPU（8.46 vs 22.31 ms；12.78 vs 46.44 ms）——详见 docs/04 §8 / docs/07。
- 当前 EFI 使用 `config.igpu-primary.template.plist` 的脱敏来源；allowlist 为 `config/nvmtl-allow.igpu-primary.txt`。iGPU 安全回退 `config.safe-igpu.plist` 仍保留。


## 2026-12-30 23:48 · 睡眠恢复

- 实测确认改用方案 A（iGPU 原生显示）后 S3 睡眠/合盖睡眠正常。**（2026-12-31 更正：该归因不完整。只要 MX350 headless 加载，dGPU `IONDRVFramebuffer` 仍会阻止合盖睡眠；真正修复见本页最后一条。）**
- 已 `sudo pmset -a disablesleep 0 sleep 0 displaysleep 0`（保持原来不合盖不自动休眠），移除 `/Library/LaunchDaemons/com.mx350.sleepguard.plist` 并 bootout/disable；`SleepDisabled=0`。
- 仓库/包已同步：`com.mx350.sleepguard.plist` 移到 `config/optional-solution-b/`（仅历史方案 B）；runtime 不再安装 sleepguard；README/AGENTS/llms/docs/verify 的睡眠描述改为“方案 A 正常，B 历史问题”。
- 备份的 sleepguard plist 在 `/Users/Shared/mx350-sleepguard-backup-20261230.plist`。


## 2026-12-31 05:12–05:45 · 睡眠真正根因 + MX350 唤醒自动恢复

- **纠正此前把“方案 A 睡眠正常”当成普遍结论**：只把显示改为 iGPU 原生并不够。MX350 的
  `IONDRVFramebuffer` 仍会因 `IONameMatch = "display"` 挂到 dGPU，使
  `AppleClamshellCausesSleep=No`；`PG106AccelState` 即使仍为 `Metal offered, headless`
  也不代表可以合盖睡。
- 失败尝试（均为再启动实测）：Block `com.apple.iokit.IONDRVSupport` 无效（`AppleBacklightExpert`
  依赖它）；只设 dGPU `IOName="#display"` 无效（`name` 仍为 data `display`，`IONDRVFramebuffer=1`）；
  只让 WindowServer 不使用 NVMTL 也无效。
- **睡眠修复**：在 DeviceProperties 的
  `PciRoot(0x0)/Pci(0x1c,0x4)/Pci(0x0,0x0)` 同时设置 `IOName="#display"`（string）和
  `name="#display"`（data）。结果 `IONDRVFramebuffer=0`、`AppleClamshellCausesSleep=Yes`，
  iGPU 与 `AppleBacklightExpert` 仍正常。`SleepDisabled=0`，不安装 sleepguard。
- **独显仍可调用**：dGPU 的 `PascalGPU`/`PG106Accel` 按 PCI 设备 ID 加载不受影响。
- **唤醒后恢复**：首次唤醒后 `PS-pmu580-ready=No`、`PS-nafll-lut-ready=No`，PG 仍显示
  `Metal offered`，但 NVK `vkCreateDevice` 失败。`pascalgpuctl reset`（DGPU ACPI OFF/ON +
  重新 POST）恢复；随后 `mx350-prepare-vulkan`、`pmu580ctl boot`、`nafll-init`、
  `lock 1442812`。验证：`MTLCopyAllDevices()` = Intel + MX350 两个设备，MX350 Metal
  compute 校验通过，`PS-pmu580-ready=Yes`、`PS-nafll-lut-ready=Yes`。
- 新守护 `com.mx350.dgpu-wake-reset` 已安装：`IORegisterForSystemPower` 在唤醒后 8 秒检查；
  PMU 未 ready 时自动 reset，PMU ready 时只补 NAFLL；源码在
  `patches/source/mx350-dgpu-wake-reset/`，日志 `/var/log/mx350-dgpu-wake-reset.log`。
  已通过真实 `pmset sleepnow` → 手动开盖唤醒验证自动 reset。不要把它误换成 sleepguard。
- 仓库更新：方案 A 模板加入 dGPU spoof；runtime 增加 `com.mx350.dgpu-wake-reset`；README、
  AGENTS、llms、docs/07 与校验脚本更新；v1.2 资产重新打包。


## 2027-01-02 03:46–04:20 · 睡眠唤醒恢复稳定化（7 轮实测）

- 第 1 轮（2027-01-02 03:46:42，手动睡眠唤醒）失败：PMU 未 ready，`pascalgpuctl reset`
  连续返回 `0xe00002d5`（busy）。原因是活跃 NVK 客户端持有 PascalGPU 的 `fSession`。
- 新增 `mx350-cpclose`：打开 PascalGPU 用户客户端，调用特权 selector 8（cp-chiudi）。
  实测 `cp-close: kr=0x0 session=0` 后 `reset: count=1` 成功。
- 第 2 轮（2027-01-02 03:51:16）：`cp-close` 与 reset 成功，但 reset 后 PMU 仍是 No；
  运行一次 `MTLCopyAllDevices`/Metal compute probe 后变为 Yes。于是把 `listmetal` probe
  加入唤醒助手。
- 第 3 轮（2027-01-02 03:57:22，手动）：`cp-close → reset → prepare-vulkan → Metal probe → nafll-init → lock`
  全自动成功；Metal 2 设备、compute 校验通过。
- 第 4 轮（2027-01-02 04:00:01，合盖）失败：reset 与 cp-close 都返回 `0xe00002d5`。
  原因是 `PG106Accel` 占住 `fCmdLock`。`kextunload -b com.nullmoth.PG106Accel` 后
  `reset: count=4` 立即成功；重新 `kextload` 后 Metal 2 设备/compute 正常。
  已把“cp-close 也 busy → 卸载 PG106Accel → reset → 重新加载”写入唤醒助手。
- 第 5、6、7 轮（2027-01-02 04:05:40、04:08:49、04:11:17，合盖）：
  **连续 3 次**自动恢复成功，日志均为 `cp-close=0 → reset → Metal probe → nafll-init/lock=0`；
  `PS-pmu580-ready=Yes`、`PS-nafll-lut-ready=Yes`、`IONDRVFramebuffer=0`、
  `AppleClamshellCausesSleep=Yes`、Metal 2 设备、compute 校验通过。
  第 4 轮失败留下的 `PS-nv-fault-count=1` 在随后三轮保持不变。
- rollout：runtime 新增 `/usr/local/sbin/mx350-cpclose`、`/usr/local/sbin/listmetal`；
  `mx350-dgpu-wake-reset.sh` 增加 cp-close、Metal probe 和 PG106Accel 卸载回退；
  源码在 `patches/source/mx350-dgpu-wake-reset/`。
- 文档更正：麦克风/摄像头改记为“本项目已知缺陷，尚未修复”，不再按个人偏好表述；补充方案 A 与
  纯 iGPU 基线的逐项对比（原生桌面相同、多一个显式可选 MX350 设备、不自动 offload、
  简单计算仍更慢），并记录隔空投送（AirDrop）与纯 iGPU 基线表现一致。
