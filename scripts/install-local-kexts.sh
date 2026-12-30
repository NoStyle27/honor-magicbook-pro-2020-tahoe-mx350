#!/bin/bash
# 把本仓库 prebuilt 的 NMIntelFB/PG106Accel 安装到 /Library/Extensions 并重建 AuxKC。
# 仅适用于同型号、macOS 26.7.3；运行前先备份 EFI/AuxKC，确保可从 U 盘 iGPU 回退。
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
  echo "请用 sudo 运行： sudo bash scripts/install-local-kexts.sh" >&2
  exit 1
fi

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC1="$REPO/prebuilt/NMIntelFB.kext"
SRC2="$REPO/prebuilt/PG106Accel.kext"
[ -d "$SRC1" ] && [ -d "$SRC2" ] || { echo "找不到 prebuilt kext：$REPO/prebuilt" >&2; exit 1; }

cat <<'EOF'
警告：这会替换 /Library/Extensions 下的 NMIntelFB.kext、PG106Accel.kext，
并重建 /Library/KernelCollections/AuxiliaryKernelExtensions.kc。
请确认：1) 同型号 HONOR MagicBook Pro 2020 (HBB-WX9) 2) macOS 26.7.3 3) 已有 U 盘 iGPU 安全 EFI。
EOF
read -r -p '确认继续请输入 YES: ' ans
[ "$ans" = "YES" ] || { echo "已取消"; exit 1; }

BK="/Users/Shared/mx350-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BK"
[ -d /Library/Extensions/NMIntelFB.kext ] && ditto /Library/Extensions/NMIntelFB.kext "$BK/NMIntelFB.kext.bak" || true
[ -d /Library/Extensions/PG106Accel.kext ] && ditto /Library/Extensions/PG106Accel.kext "$BK/PG106Accel.kext.bak" || true
[ -f /Library/KernelCollections/AuxiliaryKernelExtensions.kc ] && cp -p /Library/KernelCollections/AuxiliaryKernelExtensions.kc "$BK/AuxiliaryKernelExtensions.kc.bak"
echo "备份在 $BK"

ditto "$SRC1" /Library/Extensions/NMIntelFB.kext
ditto "$SRC2" /Library/Extensions/PG106Accel.kext
chown -R root:wheel /Library/Extensions/NMIntelFB.kext /Library/Extensions/PG106Accel.kext

kmutil create -n aux --volume-root / --allow-missing-kdk \
  -B /System/Library/KernelCollections/BootKernelExtensions.kc \
  -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
  --repository /Library/Extensions -A /tmp/AuxKC.local -z
kmutil inspect -a x86_64 -A /tmp/AuxKC.local | grep -E 'NMIntelFB|PG106Accel'
grep -q 'com.nullmoth.NMIntelFB' <(kmutil inspect -a x86_64 -A /tmp/AuxKC.local)
grep -q 'com.nullmoth.PG106Accel' <(kmutil inspect -a x86_64 -A /tmp/AuxKC.local)

AUX=/Library/KernelCollections/AuxiliaryKernelExtensions.kc
cp -p /tmp/AuxKC.local "$AUX.new"
chown root:wheel "$AUX.new"
chmod 644 "$AUX.new"
mv -f "$AUX.new" "$AUX"
rm -f /tmp/AuxKC.local

for k in nullmoth-intelfb-trail nullmoth-intelfb-attaching pga-stage3-trail; do
  nvram -d "$k" 2>/dev/null || true
done
sync
echo "已安装。请重启，然后运行 bash '$REPO/scripts/verify-state.sh' 校验 UUID。"
