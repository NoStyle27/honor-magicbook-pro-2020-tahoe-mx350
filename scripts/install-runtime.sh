#!/bin/bash
# Install the runtime payload from dist/mx350-tahoe-runtime-v1.2.tar.gz (same directory layout).
# Run: sudo bash scripts/install-runtime.sh
# It installs: /Library/GPUBundles, two /Library/Extensions kexts, /usr/local tools,
#              /Library/LaunchDaemons plists; then rebuilds AuxKC.
# It does NOT install NVIDIA firmware or touch the EFI partition.
set -euo pipefail
if [ "${EUID:-$(id -u)}" -ne 0 ]; then echo "请用 sudo 运行： sudo bash scripts/install-runtime.sh" >&2; exit 1; fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
R="$ROOT/runtime"
# allow a bundle whose payload is at $ROOT/Library directly
[ -d "$R/Library" ] || R="$ROOT"
[ -d "$R/Library/GPUBundles" ] || { echo "找不到 runtime payload：$R" >&2; exit 1; }
[ "$(sw_vers -productVersion)" = "26.7.3" ] || { echo "警告：本包只验证于 macOS 26.7.3 (25G342)，当前是 $(sw_vers -productVersion)"; read -r -p '继续？输入 YES: ' y; [ "$y" = YES ] || exit 1; }
echo '本脚本会覆盖 /Library/GPUBundles、NMIntelFB.kext、PG106Accel.kext、/usr/local 部分工具与 LaunchDaemon。'
echo '必须先有 iGPU 安全 U 盘 EFI 和 /Library/KernelCollections AuxKC 备份。'
read -r -p '确认输入 YES: ' ans; [ "$ans" = YES ] || { echo done; exit 1; }

BK="/Users/Shared/mx350-runtime-backup-$(date +%Y%m%d-%H%M%S)"; mkdir -p "$BK"
[ -d /Library/GPUBundles ] && ditto /Library/GPUBundles "$BK/GPUBundles" || true
for k in NMIntelFB.kext PG106Accel.kext; do [ -d "/Library/Extensions/$k" ] && ditto "/Library/Extensions/$k" "$BK/$k" || true; done
[ -f /Library/KernelCollections/AuxiliaryKernelExtensions.kc ] && cp -p /Library/KernelCollections/AuxiliaryKernelExtensions.kc "$BK/AuxKC.bak" || true
echo "备份：$BK"

ditto "$R/Library/GPUBundles" /Library/GPUBundles
chown -R root:wheel /Library/GPUBundles
for k in NMIntelFB.kext PG106Accel.kext; do ditto "$R/Library/Extensions/$k" "/Library/Extensions/$k"; chown -R root:wheel "/Library/Extensions/$k"; done
for f in "$R"/usr/local/bin/*; do [ -f "$f" ] && ditto "$f" "/usr/local/bin/$(basename "$f")"; done
for f in "$R"/usr/local/sbin/*; do [ -f "$f" ] && ditto "$f" "/usr/local/sbin/$(basename "$f")"; done
for f in "$R"/Library/LaunchDaemons/*.plist; do [ -f "$f" ] && cp "$f" "/Library/LaunchDaemons/$(basename "$f")" && chown root:wheel "/Library/LaunchDaemons/$(basename "$f")"; done

if [ ! -d /usr/local/share/pascalgpu/fw580 ]; then
  echo '⚠️ /usr/local/share/pascalgpu/fw580 不存在 —— 请自行取得 NVIDIA 580.196.11 固件后按上游说明放好再重启！'
fi

kmutil create -n aux --volume-root / --allow-missing-kdk \
  -B /System/Library/KernelCollections/BootKernelExtensions.kc \
  -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
  --repository /Library/Extensions -A /tmp/AuxKC.local -z
kmutil inspect -a x86_64 -A /tmp/AuxKC.local | grep -E 'NMIntelFB|PG106Accel' || true
AUX=/Library/KernelCollections/AuxiliaryKernelExtensions.kc
cp -p /tmp/AuxKC.local "$AUX.new"; chown root:wheel "$AUX.new"; chmod 644 "$AUX.new"; mv -f "$AUX.new" "$AUX"
rm -f /tmp/AuxKC.local
for s in org.mx350.vulkan-prepare org.mx350.pmu580-nafll org.mx350.ram-scanout com.mx350.boot-brightness com.mx350.lockwallpaper-guard com.mx350.dgpu-wake-reset; do
  launchctl enable system/$s 2>/dev/null || true
done
echo '运行时装好，AuxKC 已重建。接着把 EFI（完整 OpenCore）包按 docs/07 选方案放进内置盘 EFI（生成自己的 SMBIOS），再重启。'
