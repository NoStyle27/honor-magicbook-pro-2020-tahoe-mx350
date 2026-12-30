#!/bin/bash
# 本仓库的最终状态的只读检查（无需 sudo）
set -u
echo "== system"
sw_vers
echo
echo "== loaded kexts"
kmutil showloaded 2>/dev/null | grep -E 'org.mx350.pascalgpu|NMIntelFB|PG106Accel|AppleIntelCFLGraphicsFramebuffer' || echo "MISSING!"
echo
echo "== PG106Accel"
ioreg -r -c PG106Accel -d 1 -w0 2>/dev/null | grep -E 'PG106Accel(Display|State|FBVerdict|PollState|Mode)|"MetalPluginName"' | cut -c1-300 || true
echo
echo "== PascalGPU"
ioreg -r -c PascalGPU -d 1 -w0 2>/dev/null | grep -E '"PS-(version|mclk-mhz|nv-fault-count|nv-hw-channels-active|nv-switches|pcie-link|vcore-uv|temp-c)"' | cut -c1-200 || true
echo
echo "== display / EDID"
system_profiler SPDisplaysDataType 2>/dev/null | grep -E 'Resolution|UI Looks|Metal' || true
ioreg -lw0 2>/dev/null | grep -c 'IODisplayEDID' | sed 's/^/IODisplayEDID occurrences: /'
ioreg -r -c AppleBacklightDisplay -w0 2>/dev/null | grep -o -E '"(brightness-probe|linear-brightness-probe|rgsc|ggsc|bgsc)"=\{[^}]*\}' | sort -u | cut -c1-200 || true
echo
echo "== power"
pmset -g 2>/dev/null | grep -E 'SleepDisabled|^ sleep |displaysleep' || true
echo
echo "== dGPU sleep readiness / wake recovery"
ioreg -r -n GFX0 -d 1 -w0 2>/dev/null | grep -E '"IOName"|"name"' | head -3 || true
ioclasscount 2>/dev/null | grep -E 'IONDRVFramebuffer|PG106Accel =' || true
ioreg -r -k AppleClamshellState -d 1 2>/dev/null | grep -E 'AppleClamshell(CausesSleep|State)' | head -3 || true
ioreg -r -c PascalGPU -d 1 -w0 2>/dev/null | grep -E '"PS-(pmu580-ready|nafll-lut-ready|s3-wake-count|reset-seq)"' | cut -c1-200 || true
echo
echo "== launch daemons"
launchctl print system/com.mx350.sleepguard 2>/dev/null | grep -E 'state =|last exit code|runs =' | head -3 || true
launchctl print system/com.mx350.lockwallpaper-guard 2>/dev/null | grep -E 'state =|last exit code|runs =' | head -3 || true
launchctl print system/com.mx350.dgpu-wake-reset 2>/dev/null | grep -E 'state =|last exit code|runs =' | head -3 || true
tail -3 /var/log/mx350-dgpu-wake-reset.log 2>/dev/null || true
echo
echo "== static lock wallpaper"
ls -la /var/db/Wallpapers/*/Wallpaper.png 2>/dev/null || true
