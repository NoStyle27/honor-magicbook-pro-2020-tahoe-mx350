# 01 · 本机系统概览

> **2027-01-02 04:20 更新**：本机当前运行 **方案 A（iGPU 主渲染 + MX350 headless Metal）**，见 [07-two-solutions.md](07-two-solutions.md)。本文下面第 2–4 节的“最终加载 / 已验证工作”记录的是历史 **方案 B（MX350 接管内屏）** 的验证结果。

## 1. 硬件

| 项目 | 这台机器 |
|---|---|
| 型号 | HONOR MagicBook Pro 2020 HBB-WX9 |
| CPU | Intel Core i5-10210U，4C8T，基础 1.6 GHz |
| 内存 | 16 GB（板载） |
| 核显 | Intel UHD Graphics 630 / Comet Lake，`ig-platform-id = 0x3e9b0009` |
| 独显 | NVIDIA GeForce MX350 `10de:1c94`，2 GB GDDR5，PCIe Gen3 x4 |
| 内屏 | 16.1″ eDP，1920×1080 @ 60 Hz，16:9，356 × 200 mm 孔径 |
| 起点系统 | macOS 26.7.3 (25G342)，另一块 APFS 卷上曾保留 Sonoma / Windows 备份（出厂镜像） |

> **适用边界**：本仓库中的数值（356×200 mm、EDID 的 36×20 cm、boot-args、USB port map）都是为这台机器、这块屏算的。其它屏幕（例如 MX350 版是否有 2560×1600 面板）不可直接照抄。

## 2. 最终加载的驱动 / 版本

| 组件 | 版本 | UUID |
|---|---|---|
| OpenCore | 1.0.8 | — |
| `PascalGPU.kext` | 0.46.3-v7.1.3（上游） | `F38F3252-D7E0-37E5-ABAF-64A59330FDEB` |
| `NMIntelFB.kext` | 0.2.8（本仓库补丁，gamma9） | `58BF6ABA-BD95-34FD-8006-ADBF1BDDF829` |
| `PG106Accel.kext` | 0.3.3（本仓库补丁，gamma10） | `8175832A-8557-30E7-8AAF-E42AE0A19822` |
| `NVMTLDriver.bundle` | v7.0 用户态（0.1.1 plist） | sha256 `e2fe8a10…` |
| `libnvmtl_translate.dylib` | v6.23/v7.0 同版本 | sha256 `8bbaa858…` |
| `libvulkan_nouveau.dylib` | v6.23/v7.0 | sha256 `e70a62b8…` |

上游原始版本（未打本地补丁前）：

| 上游 kext | 本地保留的原始文件 sha256 |
|---|---|
| `NMIntelFB 0.2.8` | `b6fa6845efb850f220c6de4985e24421b9ee63e250a197dd7c0833f22f3f9f86` |
| `PG106Accel 0.3.3` | `d6ae729bd326ef20595b7830ef99d7526cb843f990867d266409251428c49681` |
| `PascalGPU 0.46.3` | `b97c9d75e14cfe4db86e3586b660055132dbd44eddff861b976d131f5d730b7a` |

本地最终：

| 文件 | sha256 |
|---|---|
| `/Library/Extensions/NMIntelFB.kext/Contents/MacOS/NMIntelFB` | `c64bae649e3a827db7f2a653dd26731f11e106fce841c62c4ff221689849545f` |
| `/Library/Extensions/PG106Accel.kext/Contents/MacOS/PG106Accel` | `bac49aa231918927cb71d9dadbc34ae86759714deed4358efce8cd57f9a2f9e4` |
| `/Library/KernelCollections/AuxiliaryKernelExtensions.kc` | `1e5ed15e4e951ab9d9689853dfd3fc2bf63058630981c4bce16319c3016de94a` |
| `/Volumes/TAHOE-INT/EFI/OC/config.plist`（含个人 SMBIOS，不公开） | `366f3b6b…` |

## 3. 关键配置

### boot-args（NVRAM 当前）

```text
darkwake=0 ps2kbdonly=1 -amfipassbeta -ppost pga_panel=1 pga_stage=3 \
amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 pga_pcie3=1 \
igfxonln=1 igfxfw=2 -igfxblt -igfxblr -ibtcompatbeta lilucpu=10 alcid=95 \
-btleadv -btleadvnodupfilter keepsyms=1 debug=0x100
```

- `pga_panel=1 pga_stage=3 pga_pcie3=1` 是 MX350 + NMIntelFB 面板路径必需。
- `-ppost` 触发 PascalGPU 的提前初始化；**不要**加 `-ppostacr` 等测试开关。
- `amfi=0x80 / amfi_get_out_of_my_way=0x1 / -amfipassbeta` 为 AMFI 相关（与上游一致）。
- `igfxonln=1 igfxfw=2 -igfxblt -igfxblr`、`alcid=95` 等保留自 iGPU 基线。
- `debug=0x100 keepsyms=1` 是保留用于调试的（不影响使用，愿意可去掉）。

### DeviceProperties（iGPU，关键片段）

```text
PciRoot(0x0)/Pci(0x2,0x0):
  AAPL,ig-platform-id  = 09009b3e        (0x3e9b0009)
  device-id            = 9b3e0000
  class-code           = 00800500        ← 不能丢，否则 AppleGPUWrangler 等 60 s 超时
  model                = Intel UHD Graphics 630 4K
  framebuffer-* ...    （沿用 iGPU 基线的值）
```

`SSDT-Disable-DGPU` 在 MX350 模式下**不能启用**；`Kernel->Add` 要有 `PascalGPU.kext`。其余 kext 完整清单以 `config/config.template.plist` 的 `Kernel → Add` 为准。

### AuxKC

`/Library/KernelCollections/AuxiliaryKernelExtensions.kc` 包含：

1. `com.nullmoth.NMIntelFB`（0.2.8，本地补丁）
2. `com.nullmoth.PG106Accel`（0.3.3，本地补丁）
3. `com.highpoint-tech.kext.HighPointIOP` 4.4.5
4. `com.highpoint-tech.kext.HighPointRR` 4.22.1
5. `com.apple.driver.AppleMobileDevice` 4.0（kmutil 自动拉入）

重建命令见 docs/02。

## 4. 工作 / 不工作

### 已验证工作

- 1920×1080 @ 60Hz eDP，MX350 合成（`PG106AccelDisplay=Yes`、`flips` 持续增长、`dropped_* = 0`）
- GPU 核心/显存：MCLK 2502 MHz、NAFLL 1442.812 MHz、Vcore 800 mV、PCIe Gen3 x4（`PS-pcie-link=1027`）
- `PS-nv-fault-count=0`，`PS-nv-switches=0`（16 个硬件通道）
- 亮度：AppleBacklightDisplay，亮度键、亮度滑杆；`brightness-probe/linear-brightness-probe=100`
- EDID：`eDP: synthesized 128B EDID (356x200mm, Built-in eDP)`；屏幕尺寸 16.1″
- 锁屏/登录窗颜色正常（`l10r` 转换修正后的结果）
- 内建音频输出可用。**内建麦克风、摄像头不可用**：设备能枚举、被系统识别，但实际采集不工作。这是本项目尚未修复的已知缺陷；欢迎有能力的贡献者修复
- 电池电量/充电状态、触控板、键盘、Wi‑Fi（en1）、蓝牙；**隔空投送（AirDrop）正常**。方案 A 的窗口动画、亮度与输入体验与纯 iGPU 基线一致（2027-01-02 实测）
- 内屏屏幕锁定时需要静态壁纸（见第 5 节）

### 仍未解决

- **S3 睡眠（方案 A 已解决；仅历史方案 B 未解决）** → A 需保留 dGPU `IOName`/`name=#display` spoof 与 `com.mx350.dgpu-wake-reset`；B 曾用 `disablesleep=1` 保护。见 docs/07。
- **桌面合成 fps 仍远低于 iGPU 的 60**（MX350 是离屏渲染 + CPU copy 扫描输出；见 04 第 6、7 节）。
- **内建麦克风、摄像头不可用**（设备可枚举，但采集不可用）——本项目已知缺陷，尚未修复。
- **硬件视频编解码**：MX350 没有物理 NVDEC/NVENC 引擎（`PS-ptop` 确认为 0），只能 CPU 解码。
- **Liquid Glass / 可变模糊 / Lanczos** 等 NVMTL 翻译限制仍在（不影响修正后的锁屏，但某些动态壁纸或 App 可能回退）。
- **锁屏动态航拍壁纸**：必须换静态 1080p 图（脚本见下）。

## 5. 必须做的三个收尾设置（否则体验会坏）

1. **睡眠**：当前方案 A 已恢复正常（`SleepDisabled=0`，不需要 sleepguard）；需要 dGPU DeviceProperties 的 `IOName`/`name="#display"` 和 `com.mx350.dgpu-wake-reset`。原始的 `sleep 0 displaysleep 0` 保持不变（不合盖不自动睡眠）。仅历史方案 B 使用 `config/optional-solution-b/com.mx350.sleepguard.plist` 每 300 秒 `pmset -a disablesleep 1`。
2. **锁屏静态壁纸**：`/usr/local/sbin/mx350-lockwallpaper-guard.sh` + `com.mx350.lockwallpaper-guard.plist`，发现 `/var/db/Wallpapers/*/Wallpaper.png` > 1920×1080 就用 `sips` 缩到 1920×1080。另需把 `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` 中所有 `Idle.Content`（原 `com.apple.wallpaper.choice.aerials`）换成同一份 `com.apple.wallpaper.choice.image`——只改 Desktop 不够，锁屏是 `Idle`。若不会改 plist，可先在系统设置里选一张**静态**壁纸，并把屏保设为“不使用/关闭”，然后确认锁屏不播动态航拍。
3. **不要安装新的 NVIDIA 驱动 / 改 `nvrm610.conf` 里的性能参数**；需要重编 kext 时按 docs/02。

## 6. 已被替换/验证的其它小配置

- `NVMTL_FETCH_COPY=0`、`NVMTL_NO_NVDEC/NVENC=1`（无硬件引擎）
- `NVMTL_WS_PRIVATE_KEEP_MB=64`、`NVMTL_SHARED_VRAM_BUDGET_MB=96`、`NVMTL_BIGBUF_SIGNATURE=1`
- `NVMTL_NO_ZERO_VRAM_IMAGES=0`、`NVMTL_PRETRANSLATE=1`、`NVMTL_PRETRANSLATE_THREADS=2`
- `nvmtl-allow.txt` 用上游 main 最新版本（排除 Chrome/QQ/WeChat/企业微信/WeType，允许 iconservicesagent）
- OpenCore `SetApfsTrimTimeout=0`
- `csr-active-config = 0x0A43`（SIP 部分关闭，AMFI 相关；自己选择风险）
