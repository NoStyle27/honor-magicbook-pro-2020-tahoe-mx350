# 本地补丁应用说明

两个补丁都对上游 `meqinxi-hub/mx350-macos-driver` 源码根目录执行：

```bash
cd mx350-macos-driver
patch -p1 < ../honor-magicbook-pro-2020-tahoe-mx350/patches/NMIntelFB-0.2.8-magicbook-pro-2020.patch
patch -p1 < ../honor-magicbook-pro-2020-tahoe-mx350/patches/PG106Accel-0.3.3-magicbook-pro-2020.patch
```

| 文件 | 上游基线 | 本地最终 |
|---|---|---|
| `NMIntelFB-0.2.8-magicbook-pro-2020.patch` | `kexts/NMIntelFB/intelfb.cpp` 0.2.8 原版 179,247 B | 186,950 B，gamma9，UUID `58BF6ABA-…` |
| `PG106Accel-0.3.3-magicbook-pro-2020.patch` | `kexts/PG106Accel/pg106-accel.cpp` 0.3.3 原版 131,455 B | gamma10，UUID `8175832A-…` |

已在干净基线上 `patch -p1 --dry-run` 通过。

## 直接替换

如果不想用 patch，`patches/source/` 就是打好补丁的完整文件：

- `source/NMIntelFB/` → 覆盖上游 `kexts/NMIntelFB/`（intelfb.cpp + 它内部的 headers/Info.plist）
- `source/PG106Accel/` → 覆盖上游 `kexts/PG106Accel/`

**注意**：`PG106Accel` 的编译需要用上游 `kexts/NVRM/accel/{re,iofam}` 头文件，并且**上游 accel 头文件要放在系统 IOKit 头文件前面**（`-I "$UP/accel/re" -I "$UP/accel/iofam" … -I "$KHDR/IOKit/graphics" -I "$KHDR/IOKit" -I "$KHDR"`），否则会遇到 `redefinition of 'IOAccelerator'` / `IOAccelBounds conflicts`。完整编译命令见 `docs/02-install-guide.md`。

## 各种 gamma 标记对应什么（只在本仓库的文档里）

| 标签 | 改的文件 | 作用 |
|---|---|---|
| gamma1–4 | NMIntelFB | gamma-scale（frame + connection，3-word 协议）|
| gamma5–6 | NMIntelFB | brightness-probe 参数、完整 fParameters 字典 |
| gamma7 | NMIntelFB | 物理尺寸 356×200、EDID 36×20cm/356×200mm、DDC sense success |
| gamma8 | PG106Accel | 无 plane transaction 交还给基类（保留，但不是色偏的解）|
| gamma9 | NMIntelFB | 放行 `value==NULL` 的 DDC sense 探测（eDP EDID 终于发布）|
| gamma10 | PG106Accel | **l10r 10-bit → 8-bit 顶层位修正，真正修好锁屏颜色** |
