# 致谢与来源 / Credits

> 这份名单不是机械的“参考链接”。这个仓库只是最后那颗螺丝；真正把 MX350 在 macOS 上从“不可能”做成“能用”、把大多数深坑先趟过的人，都写在这里。
> **如果你因为本项目受益，请先去上游仓库点 star、报问题或补一页文档。** 我们能补上的，是别人已经铺好的路。

## 1. 核心驱动（本仓库的直接上游）

# <strong>meqinxi-hub</strong> — <a href="https://github.com/meqinxi-hub/mx350-macos-driver">mx350-macos-driver</a> 的作者

**没有 meqinxi-hub，就没有这个项目的任何一帧。** 从 PascalGPU、NVMTLDriver、NVK shader 翻译、固件布局，到 `NMIntelFB`/`PG106Accel`，以及一篇写了一百多个版本的 README——绝大部分硬骨头都是他及其 issue 贡献者啃下来的。

- 项目：<https://github.com/meqinxi-hub/mx350-macos-driver>
- 作者：**meqinxi-hub** 及 issue 里的贡献者（如 `@lhrMac`，见 issue #6 的 ZCULL 修复）
- 许可：GPL-3.0-only（见 `LICENSE`、上游 `THIRD_PARTY_LICENSES.md`）
- 本仓库用到的版本：`v7.1`、`v7.1.3-test-bar2-zcull`（PascalGPU 0.46.3 / NMIntelFB 0.2.8）、`v7.1.4-test-pg106accel033`（PG106Accel 0.3.3）、`v7.0` 的 NVMTLDriver / NVK / shader translator / air-runtime、`v7.1` 的 tools/config。
- 本仓库的 NMIntelFB / PG106Accel 修改只是它的衍生作品。原作者的 `README.md`、`THIRD_PARTY_LICENSES.md` 中的版权与第三方声明原样保留在 `THIRD_PARTY_LICENSES.md`。

# <strong>NullMoth</strong> — <a href="https://github.com/nullmoth/nvidia-macos-driver">nvidia-macos-driver</a> 的作者与贡献者

**NullMoth Systems 和 `nvidia-macos-driver` 的贡献者**做了 `NVMTLDriver`、`libnvmtl_translate`、`libvulkan_nouveau` 的基础实现，也是 `NMIntelFB`、`PG106Accel` 与 `NVMTL` 的源头。我们最后的锁屏修复，也是直接用了他们 issue 里写出的公式。

- 项目：<https://github.com/nullmoth/nvidia-macos-driver>
- 作者：**NullMoth Systems 与贡献者**（GPL-3.0-only）
- 贡献：`NVMTLDriver`、`libnvmtl_translate`、`libvulkan_nouveau` 的上游来源；`NMIntelFB`、`PG106Accel` 与 `NVMTL` 的基础实现；issue **#413**（登录窗 gamma-scale，本仓库的 gamma 系列补丁依据）、**#199**（`imageWidth/imageHeight` → 30.5″ 问题的来源）、**#405**（MPS Lanczos / imageblock）、**#392**（Tahoe 登录窗/锁屏使用 `l10r`，并给了 `nv_iop_l10r_to_x8r8g8b8` 正确公式）。
- 本次 l10r 修复直接使用了它的公式 `0xff000000 | ((v>>6)&0xff0000) | ((v>>4)&0xff00) | ((v>>2)&0xff)`。它不是一个“可 quoted 的细节”，而是最后让锁屏颜色恢复正常的答案——**这行公式归 NullMoth 的 issue 作者，不归我们**。

## <strong>更早的源头，也同样重要</strong>

- **<a href="https://github.com/nvsaim/mothbridge-630">nvsaim/mothbridge-630</a>** — 上游 MX350 驱动最初的桥接基础，谢谢 **nvsaim**。
- **<a href="https://github.com/kitsuneislife/nmx-intel">kitsuneislife/nmx-intel</a>** — 早期 Intel/Gen9 显示侧工作的来源，谢谢 **kitsuneislife**。
- **Stefano Mastrodonato — PascalPost** — `PascalGPU.cpp` 的初始基础（MIT）。是 Stefano 先证明 Pascal 模拟/驱动这条路可走。上游的许可证记录保留了原作署名。

### 更底层的开源组件（均随上游保留许可）
- **Mesa 3D**（NVK / NAK / nvkmd，MIT）：<https://gitlab.freedesktop.org/mesa/mesa>
- **Linux kernel `drm/nouveau`**（硬件寄存器/协议参考，MIT）：<https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/drivers/gpu/drm/nouveau>
- **LLVM Project**（air-runtime `libLLVM.dylib`，Apache-2.0 WITH LLVM-exception）：<https://llvm.org/LICENSE.txt>
- **Khronos Vulkan-Loader / SPIRV-Tools**（Apache-2.0）：<https://github.com/KhronosGroup/Vulkan-Loader>、<https://github.com/KhronosGroup/SPIRV-Tools>
- **zlib**（Zlib License）：Jean-loup Gailly 和 Mark Adler
- **linux-firmware / NVIDIA Linux driver 580.196.11**：仅由用户本机按各自许可获取；本仓库不分发任何固件或闭源二进制。

## 2. Apple 的公开接口与源码（阅读参考，未分发 Apple 代码）
- **Apple Open Source — IOGraphics**：`IODisplay`、`IOFramebuffer` 的 gamma-scale、setParameter、DDC 读取逻辑，是 gamma4～gamma9 补丁的直接依据：<https://github.com/apple-oss-distributions/IOGraphics>
- **Apple Developer Documentation — `IODisplayModeInformation`**（imageWidth/imageHeight，毫米）：<https://developer.apple.com/documentation/kernel/iodisplaymodeinformation>
- **Apple IOKit 头文件 / IOAcceleratorFamily2**（`IOAccelDisplayPipe`、`IOAccelDisplayPipeTransaction2`）：仅作为内核接口参考。

## 3. OpenCore 与 kext 生态

**Acidanthera、OpenIntelWireless、VoodooI2C 和下面每一个项目的维护者与贡献者**——是你们把 OpenCore、Lilu、VirtualSMC、WhateverGreen、VoodooI2C 等打磨成了我们在本机可以依靠的地基。**谢谢你们。**

| 项目 | 链接 | 用途 |
|---|---|---|
| OpenCorePkg | <https://github.com/acidanthera/OpenCorePkg> | 引导器 1.0.8 |
| Lilu | <https://github.com/acidanthera/Lilu> | kext 注入平台 |
| VirtualSMC / SMCBatteryManager / SMCProcessor | <https://github.com/acidanthera/VirtualSMC> | SMC / 电池 / 传感器 |
| WhateverGreen | <https://github.com/acidanthera/WhateverGreen> | iGPU 帧缓冲补丁 |
| AppleALC | <https://github.com/acidanthera/AppleALC> | 内建声卡 |
| NVMeFix | <https://github.com/acidanthera/NVMeFix> | NVMe 电源管理 |
| AMFIPass | <https://github.com/dortania/OpenCore-Legacy-Patcher> 生态中的 AMFIPass.kext 1.4.1 | AMFI / 签名相关 |
| VoodooI2C / VoodooGPIO / VoodooI2CHID / VoodooInput | <https://github.com/VoodooI2C/VoodooI2C> | 触控板/手势 |
| VoodooPS2Controller | <https://github.com/RehabMan/OS-X-Voodoo-PS2-Controller>（社区维护版） | PS/2 键盘 |
| IntelBluetoothFirmware / IntelBTPatcher | <https://github.com/OpenIntelWireless/IntelBluetoothFirmware> | Intel 蓝牙固件/补丁 |
| BlueToolFixup | <https://github.com/acidanthera/BrcmPatchRAM>（BlueToolFixup 所在仓库） | 蓝牙工具链 |
| AirportItlwm / ForbiddenItlwm | <https://github.com/OpenIntelWireless/itlwm> | Intel Wi‑Fi（Tahoe 用 ForbiddenItlwm 0.8.0-alpha.1） |
| ECEnabler | <https://github.com/1Revenger1/ECEnabler> | 电池数据 |
| NoTouchID | <https://github.com/al3xtjames/NoTouchID> | 屏蔽无 TouchID 的提示 |
| GenericCardReaderFriend | <https://github.com/0xFireWolf/GenericCardReaderFriend> | 内建读卡器信息 |
| NullEthernet / NullEthernetInjector | <https://github.com/RehabMan/OS-X-Null-Ethernet> | 无网卡时的 iCloud/App Store 欺骗 |

### 原始 EFI 中保留、来源无法确认的定制项
- `SimpleHDA.kext 1.0.3`、`BTLEAdvFixup.kext 0.9.14`、`USBPorts.kext` / `USBPorts-noPro.kext`、`SSDT-BrightKey-Magicbook-Pro.aml` 等：为本机原始 Sonoma EFI 中保留下来的定制/社区文件，原作者/发布页在本次整理中无法确认。它们在 `config/config.template.plist` 中原样保留，仅供同型号参考；如要再分发请自行追溯授权。如果你知道来源，欢迎提 issue 补充。

## 4. 工具与其它
- **Mist**（下载 macOS 安装器）: <https://github.com/ninxsoft/Mist>
- **OpenCore Auxiliary Tools**（EFI 配置编辑）: <https://github.com/ic005k/OCAuxiliaryTools>
- **GenSMBIOS**（生成 SMBIOS）: <https://github.com/corpnewt/GenSMBIOS>
- **OpenCore `ocvalidate`**：OpenCorePkg 自带。
- **RDNA3-Hackintosh AFTER-TESTS**（关于“accelerator display pipe 激活时 gamma 以无 plane transaction 下发”的公开笔记）：<https://forgejo.voten.me/Voten641/RDNA3-Hackintosh>
- **HONOR MagicBook Pro 2020（HBB-WX9）** 产品规格（16.1″ 1920×1080 等）。
- 黑苹果社区：Dortania OpenCore Install Guide <https://dortania.github.io/OpenCore-Install-Guide/> 及 InsanelyMac / 远景论坛（pcbeta）等公开讨论。

## 5. 本机工作与整理
- 机器所有者：**NoStyle27**（GitHub）。
- 调试、补丁编写、编译、部署与本文档整理：NoStyle27 与 DeepSeek Harness 中的 AI 编程助手协作完成（2026-12-23 ～ 2026-12-30，最初会话来自 OpenCode，后迁移到 DeepSeek Harness）。

## 6. 许可声明

我们的本地改动以 **GPL-3.0-only** 发布。上游 `THIRD_PARTY_LICENSES.md` 里 Mesa（MIT）、LLVM（Apache-2.0）、Vulkan/SPIRV-Tools（Apache-2.0）、zlib 等许可原文依旧有效。转载或再分发本仓库时请保留 `LICENSE`、`THIRD_PARTY_LICENSES.md` 与 `CREDITS.md`。
