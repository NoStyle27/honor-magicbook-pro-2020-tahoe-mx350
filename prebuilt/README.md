# 预编译 kext（本机验证版本）

这两个 kext 是当前机器（HONOR MagicBook Pro 2020 HBB-WX9，macOS 26.7.3 25G342）加载并验证过的二进制。

| kext | CFBundleVersion | UUID | binary sha256 | 大小 |
|---|---|---|---|---|
| `NMIntelFB.kext` | 0.2.8 | `58BF6ABA-BD95-34FD-8006-ADBF1BDDF829` | `c64bae649e3a827db7f2a653dd26731f11e106fce841c62c4ff221689849545f` | 152,048 B |
| `PG106Accel.kext` | 0.3.3 | `8175832A-8557-30E7-8AAF-E42AE0A19822` | `bac49aa231918927cb71d9dadbc34ae86759714deed4358efce8cd57f9a2f9e4` | 215,832 B |

- 源码在 `patches/source/`，修改以 GPL-3.0-only 发布。**不要只拿二进制不拿源码**。
- 只适用于同型号、同 macOS 版本、同屏幕。其它机器请自行编译/验证。
- 需要上游的 `PascalGPU.kext`（v7.1.3 test，0.46.3）放在 EFI 的 `Kexts/`；`NMIntelFB`、`PG106Accel` 放 `/Library/Extensions` 走 AuxKC。
- 安装后务必重建 AuxKC 并 `kmutil showloaded` 校验 UUID；方法见 `docs/02-install-guide.md`。
