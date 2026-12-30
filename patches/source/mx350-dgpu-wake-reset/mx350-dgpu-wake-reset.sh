#!/bin/bash
# After S3 wake: if PascalGPU's wake path left PMU580 not-ready, re-POST the GPU with pascalctl reset.
# If PMU is ready, do not reset (avoids disrupting active NVK clients); just restore NAFLL clocks.
LOG=/var/log/mx350-dgpu-wake-reset.log
exec >>"$LOG" 2>&1
echo "=== $(date '+%F %T') wake reset start ==="
sleep 8
if ! /usr/sbin/ioreg -r -c PascalGPU -d 1 2>/dev/null | /usr/bin/grep -q PascalGPU; then
  echo "PascalGPU missing; nothing to do"
  exit 0
fi
pmu_ready() { /usr/sbin/ioreg -r -c PascalGPU -d 1 2>/dev/null | /usr/bin/grep -q '"PS-pmu580-ready" = "Yes"'; }
if pmu_ready; then
  echo "PMU580 ready; skipping GPU reset"
else
  echo "PMU580 not ready; attempting GPU reset"
  for attempt in 1 2 3 4 5; do
    out=$(/usr/local/sbin/pascalgpuctl reset 2>&1)
    rc=$?
    echo "reset attempt $attempt rc=$rc: $out"
    if [ $rc -eq 0 ] && echo "$out" | /usr/bin/grep -q 'kr=0x0'; then
      echo "reset result: $(/usr/sbin/ioreg -r -c PascalGPU -d 1 2>/dev/null | /usr/bin/grep 'PS-reset-result' | head -1)"
      /usr/local/sbin/mx350-prepare-vulkan
      echo "prepare-vulkan rc=$?"
      break
    fi
    sleep 5
  done
fi
if ! pmu_ready; then
  for boottry in 1 2 3 4 5; do
    bout=$(/usr/local/bin/pmu580ctl boot 2>&1)
    echo "pmu580 boot attempt $boottry: $bout"
    sleep 2
    pmu_ready && break
  done
fi
if pmu_ready; then
  if ! /usr/sbin/ioreg -r -c PascalGPU -d 1 2>/dev/null | /usr/bin/grep -q '"PS-nafll-lut-ready" = "Yes"'; then
    /usr/local/bin/pmu580ctl nafll-init
    echo "nafll-init rc=$?"
  fi
  /usr/local/bin/pmu580ctl lock 1442812
  echo "nafll lock rc=$?"
else
  echo "PMU580 still not ready; GPU compute may still work after reset, skipping NAFLL lock"
fi
echo "=== $(date '+%F %T') wake reset done ==="
