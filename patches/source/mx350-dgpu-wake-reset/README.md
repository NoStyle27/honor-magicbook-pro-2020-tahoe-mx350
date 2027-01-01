# mx350-dgpu-wake-reset

Root LaunchDaemon + helpers for restoring the headless MX350 after S3 wake.
Installed by the runtime package. It uses `IORegisterForSystemPower` and, 8 s
after wake, reads `PS-pmu580-ready` from PascalGPU.

## Recovery flow (2027-01-02, validated)

1. If PMU is already ready: skip reset; run `nafll-init` if needed and lock
   1442812 kHz.
2. If PMU is not ready: run `pascalgpuctl reset` (DGPU ACPI OFF/ON + fresh POST).
3. If reset returns `0xe00002d5` (busy because an NVK client holds `fSession`),
   run `mx350-cpclose` (privileged PascalGPU selector 8 = cp-chiudi), then retry.
4. If cp-close also returns busy (`PG106Accel` holds `fCmdLock`), run
   `kmutil unload -b com.nullmoth.PG106Accel`, retry reset, then
   `kmutil load -p /Library/Extensions/PG106Accel.kext`.
5. After a successful reset: `mx350-prepare-vulkan`; run `listmetal` once as a
   Metal probe (this initializes NVK and makes PMU ready); then `nafll-init`
   and `pmu580ctl lock 1442812`.

Files:

- `mx350-dgpu-wake-reset.c` — IORegisterForSystemPower daemon
- `mx350-dgpu-wake-reset.sh` — wake recovery script
- `mx350-cpclose.c` — privileged cp-close utility (selector 8)
- `listmetal.swift` — one-shot Metal probe (allowlist name: `listmetal`)
- `com.mx350.dgpu-wake-reset.plist` — LaunchDaemon plist

The allowlist `config/nvmtl-allow.igpu-primary.txt` already contains `listmetal`.
The helper must remain installed for solution A. Do not replace it with
`com.mx350.sleepguard`; that daemon is only for historical solution B's
`SleepDisabled=1` workaround.

Build / install:

```bash
clang -O2 -Wall -framework IOKit -framework CoreFoundation \
  -o mx350-dgpu-wake-reset mx350-dgpu-wake-reset.c
clang -O2 -Wall -framework IOKit -framework CoreFoundation \
  -o mx350-cpclose mx350-cpclose.c
swiftc -O -o listmetal listmetal.swift
sudo install -o root -g wheel -m 755 mx350-dgpu-wake-reset /usr/local/sbin/
sudo install -o root -g wheel -m 755 mx350-dgpu-wake-reset.sh /usr/local/sbin/
sudo install -o root -g wheel -m 755 mx350-cpclose /usr/local/sbin/
sudo install -o root -g wheel -m 755 listmetal /usr/local/sbin/
sudo install -o root -g wheel -m 644 com.mx350.dgpu-wake-reset.plist /Library/LaunchDaemons/
sudo launchctl bootstrap system /Library/LaunchDaemons/com.mx350.dgpu-wake-reset.plist
```

Log: `/var/log/mx350-dgpu-wake-reset.log`.
