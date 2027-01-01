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
    if echo "$out" | /usr/bin/grep -q 'kr=0xe00002d5'; then
      echo "reset busy (fSession active); cp-close via privileged user client"
      /usr/local/sbin/mx350-cpclose
      close_rc=$?
      echo "cp-close rc=$close_rc"
      if [ $close_rc -ne 0 ]; then
        echo "cp-close also busy; unloading PG106Accel to drop the lock holder"
        /usr/bin/kmutil unload -b com.nullmoth.PG106Accel
        pg_unloaded=1
        echo "PG106Accel unload rc=$?"
        sleep 1
      fi
      continue
    fi
    sleep 5
  done
fi
if [ "${pg_unloaded:-0}" = 1 ]; then
  echo "reloading PG106Accel after GPU reset"
  /usr/bin/kmutil load -p /Library/Extensions/PG106Accel.kext
  echo "PG106Accel reload rc=$?"
  sleep 2
fi
if ! pmu_ready && [ -x /usr/local/sbin/listmetal ]; then
  echo "PMU580 not ready; running one-shot Metal probe to initialize NVK/PMU"
  /usr/local/sbin/listmetal >/dev/null 2>&1
  echo "metal probe rc=$?"
  sleep 2
fi
if ! pmu_ready; then
  for boottry in $(seq 1 20); do
    bout=$(/usr/local/bin/pmu580ctl boot 2>&1)
    echo "pmu580 boot attempt $boottry: $bout"
    sleep 3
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
