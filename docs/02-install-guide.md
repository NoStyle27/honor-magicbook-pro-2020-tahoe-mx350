# 02 · 安装指南（同型号）

> **先选方案**：当前推荐 **方案 A（iGPU 主 + MX350 headless）**，见 [07-two-solutions.md](07-two-solutions.md)。本页主要描述历史 **方案 B（MX350 接管内屏）** 的安装；runtime/固件步骤两者相同，但方案 A 的 config / allowlist / boot-args 不同（见 docs/07）。**方案 A 睡眠正常，但需 dGPU `IOName`/`name=#display` spoof 与 `com.mx350.dgpu-wake-reset`；不要安装 sleepguard。**

> 仅针对 **HONOR MagicBook Pro 2020 HBB-WX9 / i5-10210U / MX350 10de:1c94 / 1920×1080 16.1″**。
> 请先通读全文，准备好 U 盘 iGPU 安全 EFI 和完整备份，再动手。

## 0. 准备与回退底线

1. 在**只走 UHD 630 的 iGPU 基线**上确认 macOS 26.7.3 可以启动；Wi‑Fi、音频、触控板、亮度等先调通。
2. 复制一份**能启动的 EFI** 到 U 盘（本机经验：U 盘 `EFI/OC/config.safe-igpu.plist` 是 `-wegnoegpu` + `SSDT-Disable-DGPU.aml` Enabled 的安全配置）。
3. 备份：`/Library/Extensions`、`/Library/KernelCollections/AuxiliaryKernelExtensions.kc`、`/Library/GPUBundles`、`/usr/local/sbin`、`/Library/LaunchDaemons`。
4. 下文中“重启”是**自动重启的 Mac 进入 OpenCore 菜单选择内置盘**；不动 U 盘安全 EFI。

## 0.5 最省事：直接用本仓库 dist 分发包

> 🚀 **只下载一个文件**：Release 里的 `mx350-tahoe-all-in-one-v1.2.tar.gz`（约 133 MB）由 CI 合并了 runtime + **完整 OpenCore EFI** + docs/config，解压后两个目录都在。除了 NVIDIA `fw580` 固件（许可原因必须自行准备），不需要再去别处找文件。

GitHub Release v1.2（<https://github.com/NoStyle27/honor-magicbook-pro-2020-tahoe-mx350/releases/tag/v1.2>）的 Assets 与 `dist/` 里有 `mx350-tahoe-runtime-v1.2.tar.gz`、`mx350-tahoe-efi-v1.2.tar.gz`（**完整 OpenCore EFI，含 ACPI/Drivers/Kexts/Tools/OpenCore.efi**）、`mx350-tahoe-source-v1.2.tar.gz`、`SHA256SUMS.txt`。这些是本机验证过的完整文件集，
不用自己追上游 release 拼装。**唯一不随包分发的是 NVIDIA `fw580` 固件（许可原因）**——请自己从合法来源准备；除此之外不再需要到别处找 kext、EFI 或工具。先 `(cd dist && shasum -a 256 -c SHA256SUMS.txt)` 校验，然后：

```bash
tar -xzf dist/mx350-tahoe-runtime-v1.2.tar.gz
tar -xzf dist/mx350-tahoe-efi-v1.2.tar.gz
bash mx350-tahoe-runtime-v1.2/scripts/preflight.sh
sudo bash mx350-tahoe-runtime-v1.2/scripts/install-runtime.sh   # 拷 GPUBundles/kext/tools，重建 AuxKC
sudo bash mx350-tahoe-efi-v1.2/scripts/install-efi.sh /Volumes/EFI  # 不动你现有 config.plist
```

然后再看 [07-two-solutions.md](07-two-solutions.md) 选方案：当前推荐 **方案 A**，用 `EFI/OC/config.igpu-primary.template.plist` 并从仓库/包内 `config/nvmtl-allow.igpu-primary.txt` 抄到 `/Library/GPUBundles/nvmtl-allow.txt`（此时必须先删 iGPU 的 `class-code`）。只有在做历史方案 B 实验时才用 `config.template.plist`。填上自己生成的 SMBIOS，保存为 `config.plist` 并 `ocvalidate`。**runtime 包不含 NVIDIA 固件**，仍需按下面/上游说明提供 `fw580`。
安装脚本会备份到 `/Users/Shared/mx350-*-backup-*`。如果硬件不对，`preflight.sh` 会 FAIL，请停止。

**AI agent 请先读 [AGENTS.md](../AGENTS.md)**；这里面有不可违反的约束、逐步执行顺序和验收表。

## 1. 从上游下载所需文件

上游 GitHub Release：<https://github.com/meqinxi-hub/mx350-macos-driver/releases>

最终使用的组合（2026-12-30）：

| 文件/来源 | 用途 |
|---|---|
| `v7.1.3-test-bar2-zcull` → `mx350-v7.1.3-bar2-subrange-zcull-test.tar.xz` | `PascalGPU 0.46.3`（放入 EFI）、`NMIntelFB 0.2.8`（要打本仓库补丁） |
| `v7.1.4-test-pg106accel033` → `PG106Accel-0.3.3-fast-poll-test.tar.xz` | `PG106Accel 0.3.3`（要打本仓库补丁） |
| `v7.0` → `mx350-v7.0-02-nvmtl-driver-and-loader.tar.xz` | `NVMTLDriver.bundle`、loader |
| `v7.0` → `03-vulkan-nvk-mesa263` / `04-shader-translator` / `05-air-runtime`（partaa/ab/ac） | `/Library/GPUBundles/nvmtl` 下的 Vulkan / translator / LLVM 运行时 |
| `v7.1` → `mx350-v7.1-01-kexts-tools-config.tar.xz` | `tools/`、`config/`、脚本等（不要用其中的旧 kext 覆盖新版本） |
| 本仓库 `patches/` | 对 0.2.8 / 0.3.3 的本地修正 |
| 本仓库 `prebuilt/` | 已编译好的最终两个 kext（可跳过编译） |

**不要**在任何地方下载或使用来源不明的完整 EFI/固件；不要分发 NVIDIA 固件。上游 release 的使用方式以其 README 为准。

## 2. 应用补丁并编译（二选一：用 prebuilt 可以跳过）

### 2.1 方法 A：直接用 prebuilt

复制 `prebuilt/NMIntelFB.kext`、`prebuilt/PG106Accel.kext` 到 `/Library/Extensions/`，见第 4 步。

### 2.2 方法 B：从源码打 patch、自己编译

在从上游源码（`main` 分支）解出的目录中，把本仓库 `patches/source/` 的对应文件覆盖进去也可以（它们就是打好补丁的完整文件）；或者：

```bash
# 在 mx350-macos-driver 源码根目录
patch -p1 < /path/to/repo/patches/NMIntelFB-0.2.8-magicbook-pro-2020.patch
patch -p1 < /path/to/repo/patches/PG106Accel-0.3.3-magicbook-pro-2020.patch
```

如果某个 patch 的基线不是上游 main 的 0.3.3，可以改用 `patches/source/PG106Accel/*.cpp` 覆盖同名文件。**必须保留上游的 GPL 版权头**。

编译环境（本机）：`MacOSX26.0.sdk` 的 Kernel headers、上游 `kexts/NVRM/accel/{re,iofam}` 等头文件。最关键的两个编译命令（路径按自己机器替换）：

```bash
SDK=/path/to/MacOSX26.0.sdk
KH="$SDK/System/Library/Frameworks/Kernel.framework/Headers"
UP=/path/to/mx350-macos-driver/kexts/NVRM
NVINC=/path/to/nvidia-580.196.11/kernel-open/common/inc

# NMIntelFB
clang++ -arch x86_64 -isysroot "$SDK" -mmacosx-version-min=15.0 -fapple-kext -mkernel -nostdinc \
  -isystem "$KH" -I "$KH" -I "$KH/IOKit" -I "$KH/IOKit/graphics" -I "$KH/IOKit/pci" \
  -I "$KH/IOKit/audio" -I "$KH/IOKit/storage" -I "$NVINC" -I ./kexts/NMIntelFB \
  -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
  -std=c++17 -fno-rtti -fno-exceptions -fno-builtin -fno-common -O2 \
  -c ./kexts/NMIntelFB/intelfb.cpp -o intelfb.o

# PG106Accel（注意：先加 accel/re、accel/iofam，再加系统 IOKit，顺序反了会与 SDK 里的
# IOAccelerator.h / IOAccelBounds 出现 redefinition）
clang++ -arch x86_64 -isysroot "$SDK" -mmacosx-version-min=15.0 -fapple-kext -mkernel -nostdinc \
  -isystem "$KH" -I "$UP/accel/re" -I "$UP/accel/iofam" -I "$UP/accel" -I "$UP" \
  -I ./kexts/PG106Accel -I ./include -I "$KH/IOKit/graphics" -I "$KH/IOKit" -I "$KH" \
  -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
  -std=c++17 -fno-rtti -fno-exceptions -fno-builtin -fno-common -O2 \
  -c ./kexts/PG106Accel/pg106-accel.cpp -o pg106-accel.o

# 链接（两次）
clang++ -arch x86_64 -isysroot "$SDK" -mmacosx-version-min=15.0 -fapple-kext -nostdlib \
  -Xlinker -kext -L"$SDK/usr/lib" -lkmodc++ -lkmod <obj>.o -o <KextName>
```

把链接产物放入对应 `.kext/Contents/MacOS/`；`Info.plist` 用上游原版不要改版本号。本机最终二进制和 sha256 见 `docs/01` 与 `prebuilt/README.md`。

## 3. 配置 OpenCore（EFI）

`config/config.template.plist` 是**已脱敏**的最终配置。它来自本机工作 EFI，只把个人 SMBIOS 字段清空。**不要直接整份覆盖**你现有 EFI——先与自己的 iGPU 基线逐项合并。关键差异：

1. `PlatformInfo → Generic`：
   - `SystemProductName = MacBookPro16,1`
   - `SystemSerialNumber / MLB / SystemUUID / ROM` → 用 GenSMBIOS（或 OpenCore configurator）**重新生成属于你的**。
2. `ACPI → Add`：`SSDT-Disable-DGPU.aml` 必须 `Enabled=false`（模板中已是）。
3. `Kernel → Add`：`PascalGPU.kext` 必须 Enabled；其它 kext 见模板。
4. `Kernel → Quirks`、`NVRAM → boot-args`：直接对照 `config/boot-args.txt`。`Add` 里的 `boot-args` 是最终生效值；**NVRAM 里的旧 boot-args 要清空或 WriteFlash**，避免沿用旧值。
5. `DeviceProperties → PciRoot(0x0)/Pci(0x2,0x0)`：保留 iGPU 的 `ig-platform-id`、`device-id`、**`class-code=00800500`**、`model` 等；不要启用 SSDT-Disable-DGPU。
6. `Misc → Security → SecureBootModel=Disabled`，`NVRAM → csr-active-config=0x0A43`（本机所用）。
7. 把 `PascalGPU.kext` 放到 `EFI/OC/Kexts/`。`NMIntelFB`、`PG106Accel` 不放 EFI，而是放 `/Library/Extensions` 走 AuxKC（上游设计）。
8. 用 `ocvalidate` 检查 config；保存一份 `config.safe-igpu.plist` 作为 U 盘回退。

## 4. 部署 NMIntelFB / PG106Accel 及 AuxKC

```bash
# 先备份
sudo cp -R /Library/Extensions /path/to/backup/Extensions.bak
sudo cp -p /Library/KernelCollections/AuxiliaryKernelExtensions.kc /path/to/backup/AuxKC.bak

sudo cp -R prebuilt/NMIntelFB.kext /Library/Extensions/
sudo cp -R prebuilt/PG106Accel.kext /Library/Extensions/
sudo chown -R root:wheel /Library/Extensions/NMIntelFB.kext /Library/Extensions/PG106Accel.kext

# 清掉旧对象再建
sudo kmutil create -n aux --volume-root / --allow-missing-kdk \
  -B /System/Library/KernelCollections/BootKernelExtensions.kc \
  -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
  --repository /Library/Extensions -A /tmp/AuxKC.local -z

sudo kmutil inspect -a x86_64 -A /tmp/AuxKC.local | grep -E 'NMIntelFB|PG106Accel'
# 应该看到 0.2.8 / 0.3.3 与五个条目（含 HighPoint、AppleMobileDevice）
sudo cp -p /tmp/AuxKC.local /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new
sudo chown root:wheel /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new
sudo chmod 644 /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new
sudo mv -f /Library/KernelCollections/AuxiliaryKernelExtensions.kc.new \
          /Library/KernelCollections/AuxiliaryKernelExtensions.kc
```

若你的机器有 Preboot 下的 AuxKC 副本（本机没有），需要同步同一份文件。之后 **重启**，`kmutil showloaded | grep -E 'NMIntelFB|PG106Accel'` 的 UUID 应为 `58BF6ABA…` 和 `8175832A…`。

## 5. 安装 NVMTL 用户态（`/Library/GPUBundles`）

按上游 v7.0 的说明解压 02/03/04/05 到 `/Library/GPUBundles/`：

- `NVMTLDriver.bundle/Contents/MacOS/NVMTLDriver`（sha256 `e2fe8a10…`）
- `nvmtl/libnvmtl_translate.dylib`（`8bbaa858…`）、`libvulkan_nouveau.dylib`（`e70a62b8…`）、`libvulkan.1.4.362.dylib`、`libSPIRV-Tools.dylib`、`libz.1.dylib`、`nvk_icd.json`、`air-runtime/`（含 libLLVM 等）
- 用本仓库 `config/nvrm610.conf` 和 `config/nvmtl-allow.txt` 覆盖，确保 `NVMTL_FETCH_COPY=0`、无 NVIDIA 硬件解码尝试等。
- 这些组件只从上游 v7.0 发布包取，不要从旧 v6.23 混搭。

## 6. 安装守护（方案 A 只需 lockwallpaper-guard；sleepguard 仅方案 B）

```bash
sudo cp config/usr_local_sbin/mx350-lockwallpaper-guard.sh /usr/local/sbin/
sudo chmod 755 /usr/local/sbin/mx350-lockwallpaper-guard.sh
sudo cp config/launchdaemons/*.plist /Library/LaunchDaemons/
sudo chown root:wheel /Library/LaunchDaemons/com.mx350.*.plist
# 仅方案 B 才需要 sleepguard：
# sudo cp config/optional-solution-b/com.mx350.sleepguard.plist /Library/LaunchDaemons/
# sudo launchctl bootstrap system /Library/LaunchDaemons/com.mx350.sleepguard.plist
sudo launchctl bootstrap system /Library/LaunchDaemons/com.mx350.lockwallpaper-guard.plist
```

- `sleepguard`（**仅历史方案 B**）：每 300s 执行 `pmset -a disablesleep 1`，保证重启后 `SleepDisabled=1`。方案 A 不要装它，保持不变 `SleepDisabled=0`；方案 A 在 runtime 中安装的是 `com.mx350.dgpu-wake-reset`，它只在唤醒后恢复 MX350，不禁用睡眠。
- `lockwallpaper-guard`：如 `/var/db/Wallpapers/*/Wallpaper.png` 又被写成 4K，把它缩回 1920×1080。
- 还要把 wallpaper Store 的 **Idle**（锁屏）从 Aerial 改成静态：手动可在“系统设置 → 墙纸”选静态图，并在“屏幕保护程序”里选静态/不使用；或参考本机做法（把 `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` 中所有 `Idle.Content` 用 `com.apple.wallpaper.choice.image` 的内容替换，先备份）。
  - **只改 `Desktop` 不够**：锁屏用的是 `Idle`。

## 7. 验证

```bash
bash scripts/verify-state.sh
python3 scripts/measure-fps.py
```

正常应看到：NMIntelFB UUID `58BF6ABA…`；PG106Accel UUID `8175832A…`；`PG106AccelDisplay=Yes`；`PG106AccelStats` 的 flips 在增长；`PS-nv-fault-count=0`；`rgsc/ggsc/bgsc=65536`；`brightness-probe=100`。
