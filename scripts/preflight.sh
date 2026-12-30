#!/bin/bash
# Read-only preflight for an AI agent or a human on the target laptop.
# Usage: bash scripts/preflight.sh   (no sudo, no changes)
set -u

fail=0; warn=0
ok()   { printf '  OK    %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; fail=$((fail+1)); }
warn() { printf '  WARN  %s\n' "$1"; warn=$((warn+1)); }

printf '== Target: HONOR MagicBook Pro 2020 HBB-WX9 / i5-10210U / MX350 / 1920x1080 16.1 eDP ==\n'
V="$(sw_vers -productVersion 2>/dev/null || echo '?')"
B="$(sw_vers -buildVersion 2>/dev/null || echo '?')"
[ "$V" = "26.7.3" ] && ok "macOS $V ($B)" || warn "macOS $V ($B)，只验证过 26.7.3 (25G342)"
CPU="$(sysctl -n machdep.cpu.brand_string 2>/dev/null || true)"
case "$CPU" in *i5-10210U*) ok "CPU: $CPU" ;; *) warn "CPU 不是 i5-10210U: ${CPU:-unknown}" ;; esac
GFX="$(system_profiler SPDisplaysDataType 2>/dev/null || true)"
case "$GFX" in *"MX350"*) ok '系统识别到 GeForce MX350' ;; *) bad '未识别到 GeForce MX350' ;; esac
case "$GFX" in *"1920 x 1080"*) ok '内屏 1920x1080' ;; *) warn '当前显示输出不是 1920x1080（或尚未初始化）' ;; esac

printf '== Booted volumes / fallback ==\n'
if [ -d /Volumes/TAHOE-INT/EFI/OC ]; then
  python3 - <<'PY' 2>/dev/null || true
import plistlib
for p in ['/Volumes/TAHOE-INT/EFI/OC/config.plist','/Volumes/TAHOE-INT/EFI/OC/config.safe-igpu.plist']:
    try:
        d=plistlib.load(open(p,'rb')); b=d['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82'].get('boot-args','')
        n=sum(1 for a in d['ACPI']['Add'] if 'Disable-DGPU' in a.get('Path','') and a.get('Enabled'))
        k=sum(1 for a in d['Kernel']['Add'] if 'PascalGPU' in a.get('BundlePath','') and a.get('Enabled'))
        print('  INFO  %-35s gpu-disable=%s PascalGPU=%s wegnoegpu=%s' % (p.split('/')[-1],n,k,'-wegnoegpu' in b))
    except Exception: pass
PY
else
  warn '未挂载内置 EFI（/Volumes/TAHOE-INT）；检查执行者是否还需要 sudo diskutil mount disk0s1'
fi
if [ -d /Volumes/MX350-USB/EFI/OC ]; then
  ok '检测到 U 盘 EFI (MX350-USB)；请确认 config.plist == config.safe-igpu.plist'
else
  warn '未挂载 U 盘 iGPU 安全 EFI（应为 config.safe-igpu.plist，-wegnoegpu，无 PascalGPU）'
fi
printf '  NOTE  没有 iGPU 安全 U 盘备份时不要安装 MX350 / 不要改 EFI。\n'

printf '== Current driver state (informational) ==\n'
if kmutil showloaded 2>/dev/null | grep -q NMIntelFB; then
  kmutil showloaded 2>/dev/null | grep -E 'org.mx350.pascalgpu|NMIntelFB|PG106Accel' | cut -c1-200
else
  warn '当前未加载 MX350 驱动（这本身不是错误：安装前通常就是 iGPU 状态）'
fi
ioreg -r -c PG106Accel -d 1 -w0 2>/dev/null | grep -E 'PG106AccelDisplay|PG106AccelStats' | cut -c1-200 || true
printf '  NOTE  debug.nmintelfb_ram=%s (正常为 3)\n' "$(sysctl -n debug.nmintelfb_ram 2>/dev/null || echo '-')"
printf '  NOTE  SleepDisabled=%s (方案 A 正常应为 0；历史方案 B 为 1)\n' "$(pmset -g 2>/dev/null | awk '/SleepDisabled/{print $2}' | head -1)"

printf '== Summary ==\n'
if [ "$fail" -eq 0 ]; then echo "PASS (warnings=$warn): 可按 docs/02-install-guide.md 与 AGENTS.md 继续；先备份。"; exit 0; else echo "FAIL=$fail warnings=$warn：不要继续；硬件/版本不匹配时应停止。"; exit 1; fi
