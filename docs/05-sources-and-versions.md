# 05 · 版本、校验和与源码索引

## 1. 本机验证环境

- macOS 26.7.3（25G342），Intel x86_64，HONOR MagicBook Pro 2020 HBB-WX9
- OpenCore 1.0.8，SMBIOS `MacBookPro16,1`
- 最终加载 UUID：PascalGPU `F38F3252-D7E0-37E5-ABAF-64A59330FDEB`、NMIntelFB `58BF6ABA-BD95-34FD-8006-ADBF1BDDF829`、PG106Accel `8175832A-8557-30E7-8AAF-E42AE0A19822`
- 上游源文件时间：2026-12-29 的 `meqinxi-hub/mx350-macos-driver` main 快照；上游 v7.1.3 的 changelog 对应 commit `7b18770`。

## 2. 上游下载清单

GitHub Release 页面：<https://github.com/meqinxi-hub/mx350-macos-driver/releases>

| 本地文件（本机 staging） | GitHub tag / asset | 本地 SHA-256（前 16 位） |
|---|---|---|
| `v7.1.3-test-kexts.tar.xz` | `v7.1.3-test-bar2-zcull` → `mx350-v7.1.3-bar2-subrange-zcull-test.tar.xz` | `4e36f942c70551f0…` |
| `v7.1.4-pg106accel033.tar.xz` | `v7.1.4-test-pg106accel033` → `PG106Accel-0.3.3-fast-poll-test.tar.xz` | `1a225c6df9938f71…` |
| `v7.1-01.tar.xz` | `v7.1` → `mx350-v7.1-01-kexts-tools-config.tar.xz` | `18efb71415b026ad…` |
| `v7.0-02.tar.xz` | `v7.0` → `mx350-v7.0-02-nvmtl-driver-and-loader.tar.xz` | `c2e1334175cfe450…` |
| `v7.0-03.tar.xz` | `v7.0` → `mx350-v7.0-03-vulkan-nvk-mesa263.tar.xz` | `34c7ac89e94b668d…` |
| `v7.0-04.tar.xz` | `v7.0` → `mx350-v7.0-04-shader-translator.tar.xz` | `310e17043b632ce7…` |
| `v7.0-05-air-runtime.tar.xz.partaa..ac` | `v7.0` → `mx350-v7.0-05-air-runtime.tar.xz.partaa/ab/ac` | 以 release 的官方 SHA256SUMS 为准 |

> v7.0 的 05 是分卷文件，须三个都下载后拼接。请用上游 release 的 `SHA256SUMS.txt` 校验完整值。

## 3. 本地补丁对哪些上游文件生效

| 补丁 | 基线 | 结果 |
|---|---|---|
| `patches/NMIntelFB-0.2.8-magicbook-pro-2020.patch` | 上游 `kexts/NMIntelFB/intelfb.cpp` 0.2.8（`staging/mx350-v713-build/src/intelfb.cpp.orig-0.2.8`，179,247 B） | gamma1–gamma9 本地改动：gamma scale、连接 3-word、brightness probe、EDID/尺寸、NULL-value DDC 等 |
| `patches/PG106Accel-0.3.3-magicbook-pro-2020.patch` | 上游 `kexts/PG106Accel/pg106-accel.cpp` 0.3.3（131,455 B） | 0.3.3-pgafix 的配对重试/诊断 + gamma8 plane-less 委派 + gamma10 l10r top-8 位转换 |

`patches/source/` 里是打好补丁的完整文件，可直接对照/编译。编译信息见 docs/02。

## 4. 最终二进制检查

```text
NMIntelFB.kext   CFBundleVersion 0.2.8   UUID 58BF6ABA-BD95-34FD-8006-ADBF1BDDF829
                 binary sha256 c64bae649e3a827db7f2a653dd26731f11e106fce841c62c4ff221689849545f  (152,048 B)
PG106Accel.kext  CFBundleVersion 0.3.3   UUID 8175832A-8557-30E7-8AAF-E42AE0A19822
                 binary sha256 bac49aa231918927cb71d9dadbc34ae86759714deed4358efce8cd57f9a2f9e4  (215,832 B)
AuxKC             sha256 1e5ed15e4e951ab9d9689853dfd3fc2bf63058630981c4bce16319c3016de94a
EFI config.plist  sha256 366f3b6bc0f81859259ec0f313c14c5df3e2f501f31d2a473b5876a211543325（含本机 SMBIOS，不在仓库）
```

## 5. 重要上游 issue / PR（阅读补丁时的上下文）

- NullMoth **#413**（登录窗无校准 → gamma-scale）：<https://github.com/nullmoth/nvidia-macos-driver/issues/413>
- NullMoth **#199**（`imageWidth/imageHeight` → About/系统信息 30.5″）：<https://github.com/nullmoth/nvidia-macos-driver/pull/199>
- NullMoth **#405**（MPSImageLanczosScale / `lanczosVerticalScale` imageblock 翻译失败）：<https://github.com/nullmoth/nvidia-macos-driver/issues/405>
- NullMoth **#392**（Tahoe 登录窗/锁屏合成到 `l10r`，以及正确转换）：<https://github.com/nullmoth/nvidia-macos-driver/issues/392>
- RDNA3-Hackintosh AFTER-TESTS（accelerator pipe 激活时 gamma 通过无 plane 的 display-pipe transaction 下发）：<https://forgejo.voten.me/Voten641/RDNA3-Hackintosh>

## 6. 关于 NVIDIA 固件

本仓库**不包含** NVIDIA 闭源驱动、GPU 微码固件、VBIOS 或 Apple 系统文件。上游 `PascalGPU` 只存 SHA-256 校验元数据；需要用户自行从 `linux-firmware` / NVIDIA Linux 驱动 580.196.11（本机所用）合法取得。请遵守相应许可与当地法律。
