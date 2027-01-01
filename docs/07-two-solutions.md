# 07 · 两种方案：iGPU 主渲染 + MX350 加速，或 MX350 接管内屏

> 2027-01-02 04:20 的状态：本机 **当前运行方案 A**（iGPU 主显示 + MX350 headless Metal）。
> 2026-12-31 新增的睡眠修复（dGPU `IOName`/`name` spoof + 唤醒恢复守护）及 2027-01-02 的稳定性修复见下文，必须与配置模板一起使用。
> 方案 B 是这之前验证过的“MX350 接管内屏”，作为历史路线仍保留配置与说明；**不建议新用户使用 B**。

## 一句话对比

| | **方案 A（当前推荐）** | **方案 B（历史路线）** |
|---|---|---|
| 内屏驱动 | `AppleIntelCFLGraphicsFramebuffer`（Apple 原生，Metal 3） | `NMIntelFB 0.2.8`（接管 eDP） |
| WindowServer 合成 | **Intel UHD 630 原生 Metal** | MX350：`NVMTLDriver` → NVK → `PG106Accel` |
| MX350 的角色 | **headless（离屏）Metal 设备**，只供显式选它的应用 | 同时做桌面合成 + 经 CPU 拷贝到 Intel 扫描内存 |
| 桌面帧率/体感 | 与纯 iGPU 基线一致：顺滑 60Hz，Liquid Glass 正常；**AirDrop 等原生体验一致** | 18–25 fps（Electron 有负载时），玻璃/动画不顺 |
| 是否自动用 MX350 | 否。`MTLCreateSystemDefaultDevice()` = Intel；需用 `MTLCopyAllDevices()` 选它 | 是，WindowServer 默认就是它 |
| 稳定性 | 2026-12-30 23:12 起运行 20 分钟无 WindowServer 崩溃，正常登录 | 出现过 `pipeline: Vulkan is not up...` 崩溃循环；还有 `waiting for PG106FB` 启动竞态 |
| 睡眠/合盖 | ✅ 已恢复：`SleepDisabled=0`，不装 sleepguard；需 dGPU `IOName`/`name` spoof 和 `com.mx350.dgpu-wake-reset` | ⛔ 历史问题：S3 唤醒黑屏/panic，需 `SleepDisabled=1` + sleepguard |
| 如何开启 | `config/config.igpu-primary.template.plist` + `config/nvmtl-allow.igpu-primary.txt` | `config/config.template.plist` + `config/nvmtl-allow.txt` |

**结论：** 如果目标是*不改动原生 iGPU 桌面体验，同时让支持多设备枚举的应用可以调用 MX350*，方案 A 可用。睡眠也已恢复正常（`SleepDisabled=0`，无需 `com.mx350.sleepguard`）。它不是“把独显压到 100%”——WindowServer 不使用 NVMTL，而且实测简单 Metal 计算 MX350 比 iGPU 还慢（见下）。如果只需要稳定桌面和睡眠、不会显式调用 MX350，纯 iGPU 基线更简单；两者的桌面、动画、隔空投送和输入设备体验相同。

### 方案 A 与纯 iGPU 基线的区别

| 对比项 | 纯 iGPU 基线（`config/config.safe-igpu.template.plist`） | 方案 A（`config/config.igpu-primary.template.plist`） |
|---|---|---|
| 内屏、WindowServer、Liquid Glass | iGPU 原生 | **相同**，不换显示驱动 |
| Metal 设备 | 1 个 Intel | 2 个：Intel 仍是默认设备，另有 MX350 headless |
| 应用自动使用 MX350 | 否 | 否；需应用用 `MTLCopyAllDevices()` 枚举后显式选择；不是自动 offload |
| 简单 Metal 计算 | iGPU 更快 | 同一测试 MX350 慢 2.6–3.6 倍，不能保证通用加速 |
| 隔空投送（AirDrop） | 正常 | 正常；与纯 iGPU 基线一致 |
| 桌面动画、亮度、触控板、音频 | 正常 | 正常；与纯 iGPU 基线一致 |
| 睡眠 / 合盖睡眠 | 正常、配置少 | 正常；但需保留 dGPU `IOName`/`name="#display"` spoof 与 `com.mx350.dgpu-wake-reset` |
| 额外组件/复杂度 | 较低 | PascalGPU、PG106Accel、allowlist、DeviceProperties、唤醒恢复守护 |

**选择建议：** 只需要稳定桌面和睡眠就选纯 iGPU 基线；确有能枚举并选择 MX350 的 Metal 应用，再选方案 A。方案 A 的优势是“零侵入原生显示体验 + 多一个可调用设备”，而不是“全系统自动加速”。

## 方案 A：iGPU 主显示 + MX350 headless 加速

### 当前 EFI 的关键设置

用 `config/config.igpu-primary.template.plist`（从当前运行配置脱敏得到）。与方案 B 的差异：

1. **不要给 iGPU 设 `class-code=00800500`**。这是方案 B 的 NMIntelFB 接管要求；方案 A 保留 AppleIntel 原生 framebuffer，设了反而会让 `AppleIntelCFLGraphicsFramebuffer` 不 keep attach，回退成 `IONDRVFramebuffer` 软件合成 → 特别卡、Liquid Glass 消失。
2. **删除 iGPU 的 `disable-external-gpu` 属性**，并且**不要 `-wegnoegpu`**；否则 dGPU 不会启用。
3. `ACPI → Add → SSDT-Disable-DGPU.aml = false`；`Kernel → Add → PascalGPU.kext = true`。
4. boot-args（完整见 `config/boot-args.igpu-primary.txt`）在 iGPU 基线之上加：
   ```text
   -ppost pga_pcie3=1 pg106accel_display=0 -nmintelfboff
   ```
   并**删除 `pga_panel=1`、`pga_stage=3`**。`pg106accel_display=0` 令 PG106Accel 走 headless；`-nmintelfboff` 让 NMIntelFB 不接管显示。
5. `/Library/GPUBundles/nvmtl-allow.txt` 用 `config/nvmtl-allow.igpu-primary.txt`：在显式 denylist 顶部加入
   `-WindowServer`、`-Dock`、`-SystemUIServer`、`-iconservicesagent`、`-WallpaperAgent` 等（完整列表见文件）。
   否则 WindowServer 会去拿 headless NVMTL 设备，登录取完 1 秒就崩回锁屏。
6. **dGPU DeviceProperties（睡眠修复必需）**：在
   `DeviceProperties → Add → PciRoot(0x0)/Pci(0x1c,0x4)/Pci(0x0,0x0)` 设置
   `IOName` = 字符串 `#display`，并设置 `name` = 数据（Data）`#display`。
   这样 `IONDRVFramebuffer` 的 `IONameMatch=display` 不再匹配 MX350。
   只改 `IOName` 不够（`name` 仍为 data `display`，实测 `IONDRVFramebuffer=1`，合盖仍不睡）。
   不要 `Block` `com.apple.iokit.IONDRVSupport`：`AppleBacklightExpert` 依赖它，会被重新加载。
7. runtime 会安装 `com.mx350.dgpu-wake-reset` 守护进程（见下文“睡眠与唤醒”）。
   它不能换成 sleepguard：sleepguard 是方案 B 的 `SleepDisabled=1` 保护，方案 A 要保持 `SleepDisabled=0`。

### 成功时的状态

```text
kmutil showloaded | grep -E 'AppleIntelCFLGraphicsFramebuffer|PG106Accel'
  AppleIntelCFLGraphicsFramebuffer 24.0.5   (iGPU 主 framebuffer)
  PG106Accel 0.3.3                          (headless Metal accelerator)

ioreg -r -c PG106Accel -d 1 -w0
  PG106AccelState = "Metal offered, headless"
  PG106AccelDisplay = No
  PG106AccelMode  = "headless (pg106accel_display=0)"
  MetalPluginName = "../../../Library/GPUBundles/NVMTLDriver"
  PG106AccelStats.flips = 0    ← 不参与扫描输出，不再有 ram_wait 30ms 的桌面代价

ioreg -r -n GFX0 -d 1 -w0 | grep -E 'IOName|name'
  IOName = "#display"
  name   = <"#display">
ioclasscount | grep IONDRVFramebuffer
  IONDRVFramebuffer = 0
ioreg -r -k AppleClamshellState -d 1 | grep AppleClamshellCausesSleep
  AppleClamshellCausesSleep = Yes

log show ... | grep WindowServer ...
  NVMTLDriver: denied by list: no device for WindowServer
```

`MTLCopyAllDevices()` 的结果（2026-12-30 23:16 实测）：

```text
[0] Intel(R) UHD Graphics 630  (lowPower=true, unified=true, 系统默认)
[1] NVIDIA GeForce MX350 (PascalGPU)
    (NVMTL over NVIDIA GeForce MX350 (PascalGPU) (NVK GP107))
    (lowPower=false, unified=false)
```

`MTLCreateSystemDefaultDevice()` 返回 Intel。系统应用/只拿默认设备的应用仍然走 iGPU；支持枚举 GPU 的软件才能挑 MX350。

### 睡眠与唤醒：dGPU spoof 与自动恢复（2026-12-31 首修；2027-01-02 稳定化）

**合盖不再睡眠的根因是 dGPU 的 `IONDRVFramebuffer`。**
`IONDRVFramebuffer` 的匹配条件包含 `IONameMatch = "display"`；NVIDIA 的
IOPCIDevice 同时有 `IOName="display"` 和 data 属性 `name=<"display">`。
IONDRV 会在 MX350 上挂一个 phantom framebuffer，使 macOS 把 dGPU 当成额外显示设备，
结果 `AppleClamshellCausesSleep=No`；此时 `PG106AccelState` 仍可能是
`Metal offered, headless`，所以只看加速器状态会误判。

在 `config/config.igpu-primary.template.plist` 的
`DeviceProperties → Add → PciRoot(0x0)/Pci(0x1c,0x4)/Pci(0x0,0x0)` 中同时设置：

```text
IOName = "#display"      # string
name   = b"#display"     # data
```

实测结果：

```text
IONDRVFramebuffer = 0
AppleClamshellCausesSleep = Yes
AppleIntelCFLGraphicsFramebuffer + AppleBacklightExpert 仍正常
```

只改 `IOName` 不够：`name` 仍为 `display` 时 `IONDRVFramebuffer` 仍为 1。
也不要直接 `Block` `IONDRVSupport`；`AppleBacklightExpert` 依赖它，Block 会被依赖重新加载。

**唤醒后 MX350 恢复。** 即便上述修复成功，PascalGPU 自己的 S3 wake 路径仍可能留下
`PS-pmu580-ready=No`、`PS-nafll-lut-ready=No`；此时 `PG106Accel` 显示
`Metal offered`，但 NVK 的 `vkCreateDevice` 会以 `VK_ERROR_OUT_OF_DEVICE_MEMORY`
失败，`MTLCopyAllDevices()` 只剩 Intel。

runtime 中的 `com.mx350.dgpu-wake-reset` 在唤醒后检查状态：

- `PS-pmu580-ready=Yes`：不 reset，只补 `pmu580ctl nafll-init` 和 `pmu580ctl lock 1442812`。
- PMU 未 ready：先 `pascalgpuctl reset`（DGPU ACPI OFF/ON + 重新 POST）。
  - reset 返回 `0xe00002d5`（`fSession` 被活跃 NVK 客户端占用）时，运行
    `mx350-cpclose`（PascalGPU 特权 selector 8，cp-chiudi）关闭会话，再重试 reset。
  - 若 cp-close 也返回 `0xe00002d5`，说明 `PG106Accel` 占着 `fCmdLock`：
    先 `kmutil unload -b com.nullmoth.PG106Accel`，reset 成功后
    `kmutil load -p /Library/Extensions/PG106Accel.kext` 重新加载加速器。
  - reset 成功后执行 `mx350-prepare-vulkan`；再运行允许列表内的 `listmetal`
    （Metal probe）初始化一次 NVK，使 PMU 就绪；最后执行 `nafll-init` 和 `lock 1442812`。

日志在 `/var/log/mx350-dgpu-wake-reset.log`。守护进程/辅助程序源码在
`patches/source/mx350-dgpu-wake-reset/`（含 `mx350-cpclose.c`、`listmetal.swift`）。
没有守护进程运行时，手动按同样的命令顺序也可以恢复。

**2027-01-02 的实际验证（7 轮，均在本机同一启动内）：**

| 轮次 | 时间（2027-01-02，UTC+8） | 结果 |
|---|---|---|
| 1 | 2027-01-02 03:46:42 唤醒 | 失败：reset busy，没有 cp-close 路径 |
| 2 | 2027-01-02 03:51:16 唤醒 | 部分：cp-close 成功、reset 成功；PMU 需后续 Metal probe |
| 3 | 2027-01-02 03:57:22 唤醒 | 通过：reset → probe → NAFLL 全链 |
| 4 | 2027-01-02 04:00:01 合盖唤醒 | 失败：cp-close 也 busy（`PG106Accel` 持锁）；加入卸载回退 |
| 5 | 2027-01-02 04:05:40 合盖唤醒 | 通过 |
| 6 | 2027-01-02 04:08:49 合盖唤醒 | 通过 |
| 7 | 2027-01-02 04:11:17 合盖唤醒 | 通过；连续 3 次合盖成功 |

通过的标准：唤醒后 `MTLCopyAllDevices()` 返回 Intel + NVIDIA MX350，MX350 Metal compute
校验通过，`PS-pmu580-ready=Yes`、`PS-nafll-lut-ready=Yes`。日志中能看到
`cp-close`、`reset`、`metal probe`、`nafll-init` 的 `kr=0x0`。
第 4 轮的 `PG106Accel` 回退是手动验证：卸载后立刻 `reset count=4` 成功，重新加载后
`MTLCopyAllDevices()` 仍为 2。第 7 轮后 `PS-nv-fault-count` 保持为 1（第 4 轮失败留下），
连续成功后没有继续增加。

注意：唤醒后的前几秒 `AppleClamshellCausesSleep` 可能短暂仍为 No；
等状态恢复、确认它为 Yes 后再合盖。不要把 dGPU 的 `IOName`/`name` 改回 `display`，
也不要删除 `com.mx350.dgpu-wake-reset`。

### 实测：它能分担多少？

同一段 Metal compute kernel，分别在两个设备上跑（Swift + `MTLCopyAllDevices`，2026-12-30 23:20）：

| 负载 | Intel UHD 630 | MX350 (NVMTL) | 结果 |
|---|---:|---:|---|
| 8M 元素 ×16 次 FMA（访存+算术） | 8.46 ms | 22.31 ms | MX350 更慢 |
| 2M 元素 ×512 次 FMA（算力型） | 12.78 ms | 46.44 ms | MX350 更慢 |

两个设备都算出了正确结果（`c[12345]` 校验通过），证明调用链是通的；但**以当前的 NVK/NVMTL 版本，简单计算的端到端表现 iGPU 更快 2.6–3.6 倍**。所以“让系统强行用它”没有收益；只有特定应用自己选择 MX350、或把可拆分的批量任务让它在后台并行做时才可能带来增量。不要拿它当通用加速器。

### 如何从方案 B / iGPU 基线切换

1. 备份当前 EFI 的 `config.plist`。
2. 用 `config/config.igpu-primary.template.plist`，生成自己的 SMBIOS（Serial/MLB/SystemUUID/ROM）后保存为 `config.plist`（不要直接套占位符）。
3. `/Library/GPUBundles/nvmtl-allow.txt` ← `config/nvmtl-allow.igpu-primary.txt`。
4. `debug.nmintelfb_ram` 应为 3（在 iGPU 模式下它仍会被设，但不意味着 NMIntelFB 在显示）。
5. 重启；用上面的“成功时状态”检查。

方案 A 还需保留模板里的 dGPU `IOName`/`name="#display"` 并加载 runtime 的
`com.mx350.dgpu-wake-reset`；否则睡眠/唤醒后 MX350 会失效。详见本页的
“睡眠与唤醒”。

## 方案 B：MX350 接管内屏（历史，不推荐）

- 需要 `pga_panel=1 pga_stage=3`、`pga_pcie3=1 -ppost`，不设 `pg106accel_display=0`。
- `NMIntelFB` 接管 iGPU 显示，`PG106Accel` 走 `display-attached ... + render offload`，WindowServer 合成在 MX350，再 CPU 拷到 NMIntelFB 的 RAM 扫描缓冲。
- 这个方案能证明 MX350 能工作、也能 1080p；但桌面 2D 合成付出每帧 `ram_wait` + copy 的代价：DSH/Electron 有负载时 18–25fps；暂停 Electron 的轻量 CA 动画平均约 53fps（仍不稳定 60）。锁屏/登录窗的色偏（l10r）与 16.1″ 尺寸等修复都是在这个方案里完成的。
- 之后遇到的稳定性问题：
  - WindowServer 的 `COREANIMATION` abort：`pipeline: Vulkan is not up in this process`（2026-12-30 20:35、22:58 前的多次），之后 `CoreDisplay` 断言循环。
  - 启动时 `PG106Accel` 错过 `NMIntelFB` 的 publish：`PG106AccelState = waiting for PG106FB`，`PG106AccelPollState ... c0=0`；`PS-pmu580-ready` 永远不出现，`mx350-pmu580-nafll` 超时。
  - 这些问题不是“装错 kext”，是两条方案的合成/启动时序限制；**方案 B 不要用于日常**。

## 相关文件

- `config/config.igpu-primary.template.plist` — 方案 A 的 EFI 配置模板（脱敏）
- `config/nvmtl-allow.igpu-primary.txt` — 方案 A 的 NVMTL 进程白名单（WindowServer 等 UI 被 deny）
- `config/boot-args.igpu-primary.txt`
- `config/config.template.plist` — 方案 B 的 EFI 配置模板（旧）
- `config/nvmtl-allow.txt` / `config/boot-args.mx350-primary.txt` — 方案 B
- `config/config.safe-igpu.template.plist` — 任何方案失败时的 iGPU 安全回退
- `patches/source/mx350-dgpu-wake-reset/` — 唤醒恢复守护源码与安装说明
- 历史记录：`docs/04-performance.md`、`docs/06-changelog.md`
