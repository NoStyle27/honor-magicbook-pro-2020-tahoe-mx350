# mx350-dgpu-wake-reset

Minimal root LaunchDaemon installed by the runtime package. It uses
`IORegisterForSystemPower` and, after S3 wake, reads `PS-pmu580-ready` from
PascalGPU.

- Ready: leaves the GPU alone and restores NAFLL (`nafll-init`, `lock 1442812`).
- Not ready: runs `pascalgpuctl reset` (ACPI OFF/ON + fresh VBIOS POST),
  re-stages firmware with `mx350-prepare-vulkan`, tries `pmu580ctl boot`, then
  initializes/locks NAFLL when PMU is ready.

Do not remove this daemon from solution A: with the dGPU DeviceProperties
`IOName`/`name = "#display"` fix, sleep and clamshell sleep work, but PascalGPU's
own S3 wake path can leave PMU580 not-ready and NVK device creation failing.
The daemon restores the headless MX350 automatically.

Build:

```bash
clang -O2 -Wall -framework IOKit -framework CoreFoundation \
  -o mx350-dgpu-wake-reset mx350-dgpu-wake-reset.c
sudo install -o root -g wheel -m 755 mx350-dgpu-wake-reset /usr/local/sbin/
sudo install -o root -g wheel -m 755 mx350-dgpu-wake-reset.sh /usr/local/sbin/
sudo install -o root -g wheel -m 644 com.mx350.dgpu-wake-reset.plist /Library/LaunchDaemons/
sudo launchctl bootstrap system /Library/LaunchDaemons/com.mx350.dgpu-wake-reset.plist
```

Log: `/var/log/mx350-dgpu-wake-reset.log`.
