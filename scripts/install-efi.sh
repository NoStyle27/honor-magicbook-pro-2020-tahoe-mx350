#!/bin/bash
# Copy the EFI payload from dist/mx350-tahoe-efi-v1.2.tar.gz to a mounted EFI System Partition.
# Usage: sudo bash scripts/install-efi.sh /Volumes/EFI
# This keeps the target's existing config.plist (it does NOT fill in SMBIOS for you).
set -euo pipefail
if [ "${EUID:-$(id -u)}" -ne 0 ]; then echo '请用 sudo 运行' >&2; exit 1; fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -d "$ROOT/EFI/OC" ] || { echo "找不到 EFI payload ($ROOT/EFI/OC)；请解压 mx350-tahoe-efi-v1.2.tar.gz 后在包根目录运行" >&2; exit 1; }
DST="${1:-}"
[ -n "$DST" ] || { echo '用法: sudo bash scripts/install-efi.sh /Volumes/EFI'; exit 1; }
if [ -d "$DST/EFI/OC" ]; then TARGET_EFI="$DST"; elif [ -d "$DST/OC" ]; then TARGET_EFI="$(dirname "$DST")"; else echo "在 $DST/EFI/OC 找不到可写的 EFI"; exit 1; fi
[ -d /Volumes/TAHOE-INT/EFI/OC ] && echo '⚠️ 当前内置盘 EFI（TAHOE-INT）会被改动。请确保已有 U 盘 iGPU 安全 EFI 并能从 F12 启动它。'

BK="/Users/Shared/mx350-efi-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
# 备份现有 EFI 的 OC 目录（保留原有 config）
(cd "$TARGET_EFI" && tar -czf "$BK" EFI/OC/ACPI EFI/OC/Drivers EFI/OC/Kexts EFI/OC/Resources EFI/OC/Tools EFI/OC/OpenCore.efi EFI/OC/config.plist 2>/dev/null || true)
echo "备份：$BK"

# Payload includes EFI/BOOT and EFI/OC (templates only, no personal config.plist).
rm -rf "$TARGET_EFI/EFI/BOOT.tmp" 2>/dev/null || true
ditto "$ROOT/EFI/BOOT" "$TARGET_EFI/EFI/BOOT" 2>/dev/null || true
for d in ACPI Drivers Kexts Resources Tools; do ditto "$ROOT/EFI/OC/$d" "$TARGET_EFI/EFI/OC/$d"; done
cp "$ROOT/EFI/OC/OpenCore.efi" "$TARGET_EFI/EFI/OC/OpenCore.efi"
cp "$ROOT/EFI/OC/config.template.plist" "$TARGET_EFI/EFI/OC/config.template.plist"
cp "$ROOT/EFI/OC/config.safe-igpu.template.plist" "$TARGET_EFI/EFI/OC/config.safe-igpu.template.plist"
cp "$ROOT/EFI/OC/config.igpu-primary.template.plist" "$TARGET_EFI/EFI/OC/config.igpu-primary.template.plist"

python3 - "$TARGET_EFI/EFI/OC/config.plist" <<'PY'
import plistlib,sys
try:
    d=plistlib.load(open(sys.argv[1],'rb'))
    g=d['PlatformInfo']['Generic']; sn=g.get('SystemSerialNumber','')
    pg=any(k.get('Enabled') and 'PascalGPU' in k.get('BundlePath','') for k in d['Kernel']['Add'])
    dis=any(a.get('Enabled') and 'Disable-DGPU' in a.get('Path','') for a in d['ACPI']['Add'])
    print('当前 config.plist: PascalGPU=%s SSDT-Disable-DGPU=%s serial=%s...' % (pg,dis,sn[:3]))
    if 'REPLACE' in sn: print('❌ 还是模板占位序列号：请先用 GenSMBIOS 生成自己的 SMBIOS 再重启。')
    elif not pg: print('⚠️ 当前 config.plist 没有 PascalGPU.kext；这是 iGPU 安全配置。请按 docs/07 选方案并把对应模板合并成 config.plist（推荐 A）。')
    if dis: print('⚠️ SSDT-Disable-DGPU 仍启用：两个新方案都必须关闭；若还在用 iGPU 安全配置则属正常。')
except Exception as e: print('读 config.plist 失败：',e)
PY
sync
echo 'EFI 文件（完整 OpenCore）已复制。不要直接重启：请先按 docs/07 选方案、用你自己的 SMBIOS 合并 config，运行 bash scripts/preflight.sh 检查。'
