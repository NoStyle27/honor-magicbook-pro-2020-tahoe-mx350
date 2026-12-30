# 03 · 排错、回退与救砖

## 1. 先记住的恢复路径

**U 盘 `MX350-USB` 的 EFI 始终保留为 iGPU 安全配置**：

- `EFI/OC/config.safe-igpu.plist`：boot-args 带 `-wegnoegpu -nmintelfboff`；`ACPI → Add → SSDT-Disable-DGPU.aml = Enabled`；`Kernel → Add` 不包含 PascalGPU/NMIntelFB/PG106Accel。
- F12 启动菜单 → 选 U 盘 EFI → 进入 iGPU 系统。
- 进入后不要动 `/Library/Extensions` 除非要回退；先备份现场。

恢复 iGPU 的步骤（在 iGPU 会话里）：

```bash
# 1) 用备份的 iGPU config 覆盖内置盘 EFI/OC/config.plist
sudo diskutil mount disk0s1
sudo cp /Volumes/TAHOE-INT/EFI/OC/config.safe-igpu.plist /Volumes/TAHOE-INT/EFI/OC/config.plist
# 2) 如 PascalGPU.kext 在 Kexts 目录里，可移走（config 无其 Add 项就不会加载）
# 3) 还原 /Library/Extensions 与 AuxKC 的备份（例：安装前自己的备份）
sudo cp -R /path/to/backup/Extensions.bak/. /Library/Extensions/
sudo cp -p /path/to/backup/AuxKC.bak /Library/KernelCollections/AuxiliaryKernelExtensions.kc
sudo reboot
```

> 没有现成备份时：把 `/Library/Extensions/NMIntelFB.kext` 和 `PG106Accel.kext` 删除或移走（只留 HighPoint 等原本的），把 U 盘上的 `config.safe-igpu.plist` 复制为内置盘 `config.plist`，然后用 `kmutil create ... --repository /Library/Extensions` 重建 AuxKC；重启即回到 iGPU。

## 2. 常见症状

| 现象 | 原因 / 处理 |
|---|---|
| 开机进 OpenCore 菜单后黑屏/花屏 | 先 F12 进 U 盘 iGPU 安全 EFI；检查 EFI 的 `config.plist` 是否有 `PascalGPU.kext`、`SSDT-Disable-DGPU` 是否 Enabled；`ocvalidate` 检查。 |
| 进系统但 `PG106AccelDisplay=No`，只有 iGPU 软渲染 | 配对失败。`ioreg -r -c PG106Accel -w0 \| grep -E 'PollState|Verdict|State'`；看 `log show --last 5m \| grep -E 'pgaFbInfo\|PG106Accel'`。确认 `pga_panel=1 pga_stage=3 pga_pcie3=1` 在 **NVRAM 实际 boot-args**（`nvram boot-args`），不是只在 config 里。 |
| 亮度低、锁屏暗或对比高、`GetUserBrightness ... failed` | gamma6 的 probe 修复没生效或不是本地 NMIntelFB。确认 UUID `58BF6ABA…`。检查 `ioreg AppleBacklightDisplay` 的 brightness-probe/linear-brightness-probe。 |
| **锁屏偏色、发暗、过饱和，解锁后几秒恢复** | 不是 gamma：是 `l10r` 的 10→8 位转换。必须用 gamma10 的 PG106Accel（UUID `8175832A…`）。旧版 `PgaXr10Lut` 会把 512→64。见 06-changelog 的 gamma10。 |
| 锁屏壁纸跳动/抽动 | `wallpaper Store` 的 `Idle.Content` 还是 Aerial 动态视频。按 02 的第 6 步改成静态图。 |
| 屏幕尺寸显示 30.5″ | 上游 0.2.8 没填 `IODisplayModeInformation.imageWidth/imageHeight`；本地 gamma7 起填 356×200。确认加载了本地 NMIntelFB 且是 58BF6ABA。 |
| 睡眠/合盖后黑屏 → WindowServer 崩溃 → panic | 这是**历史方案 B（MX350 接管内屏）**的问题；当前方案 A 睡眠已正常（需 dGPU `IOName`/`name=#display` 和 `com.mx350.dgpu-wake-reset`）。若仍用 B：保持 `pmset -g \| grep SleepDisabled` = 1、`com.mx350.sleepguard` 已 bootstrap。 |
| 外接 HDMI 乱/没声音 | 本指南只调通内屏；HDMI 不保证。不要用 `ifb_nohdmi=1`（会禁用 HDMI 输出）。 |
| 开机很慢 / Wi‑Fi 或蓝牙一开始不连 | 偶发 Wi‑Fi 慢；等登录后重连或重启。不要反复重建 system extension。 |
| 更新 macOS 后全部失效 | 系统更新会改变 kext ABI 和 AuxKC；需要重新按本文档构建/验证。请先备份。 |

## 3. 关键诊断命令

```bash
# 加载的 kext/UUID
kmutil showloaded | grep -E 'org.mx350.pascalgpu|NMIntelFB|PG106Accel'

# 配对与计数
ioreg -r -c PG106Accel -d 1 -w0 | grep -E 'PG106Accel(Display|Stats|PollState|FBVerdict|Mode)'

# GPU 状态
ioreg -r -c PascalGPU -d 1 -w0 | grep -E 'PS-(mclk-mhz|nv-fault-count|nv-hw-channels-active|pcie-link|version|vcore-uv)'

# 显示器
ioreg -r -c AppleBacklightDisplay -w0 | grep -E 'IODisplayParameters|DisplayProductID'
system_profiler SPDisplaysDataType | head -40

# 日志（sudo，否则 log show 不能运行）
sudo log show --last 10m --style compact | grep -E 'NMIntelFB|PG106Accel|GetThermalCompensation|GetUserBrightness'
```

- 正常：`PG106AccelDisplay = Yes`，`flips` 递增，`PS-nv-fault-count=0`，没有 `dropped_*`。
- `GetThermalCompensationAttributes` 的 6 条报错在最终版本里**仍可能出现**（每次启动 6 条），它们不是锁屏色偏的根因；锁屏颜色由 l10r 转换决定。
- `GetUserBrightness ... failed` 应 0 次。

## 4. 重建 AuxKC（安装/回退通用）

```bash
sudo kmutil create -n aux --volume-root / --allow-missing-kdk \
  -B /System/Library/KernelCollections/BootKernelExtensions.kc \
  -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
  --repository /Library/Extensions -A /tmp/AuxKC.new -z
sudo kmutil inspect -a x86_64 -A /tmp/AuxKC.new | grep -E 'NMIntelFB|PG106Accel'
# 确认无误后原子替换：
sudo cp -p /tmp/AuxKC.new /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new
sudo chown root:wheel /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new
sudo chmod 644 /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new
sudo mv -f /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new /Library/KernelCollections/AuxiliaryKernelExtensions.kc
```

`kmutil create` 必须在 **/Library/Extensions 已放入正确 kext** 后再跑；只用 `kmutil rebuild` 有时读到旧缓存。

## 5. 什么是“安全 iGPU 配置”

U 盘保留的 config 必须是：

- `boot-args` 包含 `-wegnoegpu -nmintelfboff`（以及 iGPU 基线的 `igfxonln=1 ... alcid=95 ...`）
- `ACPI → Add → SSDT-Disable-DGPU.aml` = Enabled
- `Kernel → Add` 没有 `PascalGPU.kext`
- 不写入会导致 MX350 kext 加载的 NVRAM 值

只要 U 盘如此，即使内置 EFI 或 AuxKC 弄坏，也可以用 F12 从 U 盘进入恢复。
