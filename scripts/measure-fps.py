#!/usr/bin/env python3
"""采样 PG106AccelStats，打印 fps / ram_wait / ram_copy / dropped 等。

用法：python3 scripts/measure-fps.py [次数] [每次秒数]
注意：测试时屏幕需要有动态内容（拖动窗口、播放动画），静止桌面数值无意义。
"""
import re
import subprocess
import sys
import time

N = int(sys.argv[1]) if len(sys.argv) > 1 else 3
SEC = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0


def stats():
    out = subprocess.check_output(
        ["ioreg", "-r", "-c", "PG106Accel", "-d", "1", "-w0"],
        text=True, errors="ignore",
    )
    m = re.search(r'"PG106AccelStats" = \{(.*?)\}', out)
    if not m:
        raise SystemExit("找不到 PG106AccelStats（PG106Accel 没加载？）")
    return {k: int(v) for k, v in re.findall(r'"([^"]+)"=([0-9]+)', m.group(1))}


for i in range(N):
    a = stats()
    t = time.time()
    time.sleep(SEC)
    b = stats()
    dt = time.time() - t
    df = b.get("flips", 0) - a.get("flips", 0)
    print(
        f"#{i+1}: dt={dt:.1f}s flips+{df}  fps={df/dt:.1f}  "
        f"ram_wait={(b['ram_wait_us']-a['ram_wait_us'])/max(df,1)/1000:.1f}ms  "
        f"ram_copy={(b['ram_copy_us']-a['ram_copy_us'])/max(df,1)/1000:.1f}ms  "
        f"drops={sum(v for k,v in b.items() if 'drop' in k)}  "
        f"timeouts={b.get('stamp_timeouts',0)}"
    )
print("total:", {k: stats().get(k) for k in ("frames", "flips", "frames_ramflip", "dropped_flip", "dropped_copy", "stamp_timeouts")})
