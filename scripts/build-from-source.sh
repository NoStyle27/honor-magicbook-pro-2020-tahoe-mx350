#!/bin/bash
# 从本仓库 patches/source 的完整修改源码重新编译两个 kext。
#
# 需要手动指定：
#   MX350_SRC=/path/to/mx350-macos-driver      上游源码树（提供 kexts/NVRM/accel 头文件）
#   SDK=/path/to/MacOSX26.0.sdk                macOS 26 SDK（含 Kernel.framework/Headers）
#   NVINC=/path/to/nvidia-580.196.11/kernel-open/common/inc
# 输出到 OUT（默认 ./build-out）
set -euo pipefail
: "${MX350_SRC:?请设置 MX350_SRC 为上游 mx350-macos-driver 源码根目录}"
: "${SDK:?请设置 SDK 为 MacOSX26.0.sdk 路径}"
: "${NVINC:?请设置 NVINC 为 nvidia kernel-open/common/inc 路径}"
OUT="${OUT:-$PWD/build-out}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
KH="$SDK/System/Library/Frameworks/Kernel.framework/Headers"
UP="$MX350_SRC/kexts/NVRM"
mkdir -p "$OUT"

COMMON=(-arch x86_64 -isysroot "$SDK" -mmacosx-version-min=15.0 -fapple-kext -mkernel -nostdinc
        -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT
        -std=c++17 -fno-rtti -fno-exceptions -fno-builtin -fno-common -O2
        -Wno-unused-parameter -Wno-inconsistent-missing-override -Wno-unused-function)

echo "== NMIntelFB"
clang++ "${COMMON[@]}" -isystem "$KH" -I "$KH" -I "$KH/IOKit" -I "$KH/IOKit/graphics" \
  -I "$KH/IOKit/pci" -I "$KH/IOKit/audio" -I "$KH/IOKit/storage" -I "$NVINC" \
  -I "$REPO/patches/source/NMIntelFB" \
  -c "$REPO/patches/source/NMIntelFB/intelfb.cpp" -o "$OUT/intelfb.o"
clang++ -arch x86_64 -isysroot "$SDK" -mmacosx-version-min=15.0 -fapple-kext -nostdlib \
  -Xlinker -kext -L"$SDK/usr/lib" -lkmodc++ -lkmod "$OUT/intelfb.o" -o "$OUT/NMIntelFB"
mkdir -p "$OUT/NMIntelFB.kext/Contents/MacOS"
cp "$OUT/NMIntelFB" "$OUT/NMIntelFB.kext/Contents/MacOS/NMIntelFB"
cp "$REPO/patches/source/NMIntelFB/Info.plist" "$OUT/NMIntelFB.kext/Contents/Info.plist"

echo "== PG106Accel"
# 注意 include 顺序：accel/re、accel/iofam 必须在系统 IOKit 前
clang++ "${COMMON[@]}" -isystem "$KH" -I "$UP/accel/re" -I "$UP/accel/iofam" -I "$UP/accel" -I "$UP" \
  -I "$REPO/patches/source/PG106Accel" -I "$KH/IOKit/graphics" -I "$KH/IOKit" -I "$KH" \
  -c "$REPO/patches/source/PG106Accel/pg106-accel.cpp" -o "$OUT/pg106-accel.o"
clang++ -arch x86_64 -isysroot "$SDK" -mmacosx-version-min=15.0 -fapple-kext -nostdlib \
  -Xlinker -kext -L"$SDK/usr/lib" -lkmodc++ -lkmod "$OUT/pg106-accel.o" -o "$OUT/PG106Accel"
mkdir -p "$OUT/PG106Accel.kext/Contents/MacOS"
cp "$OUT/PG106Accel" "$OUT/PG106Accel.kext/Contents/MacOS/PG106Accel"
cp "$REPO/patches/source/PG106Accel/Info.plist" "$OUT/PG106Accel.kext/Contents/Info.plist"

dwarfdump --uuid "$OUT/NMIntelFB" "$OUT/PG106Accel" 2>/dev/null || true
shasum -a 256 "$OUT/NMIntelFB" "$OUT/PG106Accel"
echo "完成：$OUT/NMIntelFB.kext 和 $OUT/PG106Accel.kext"
