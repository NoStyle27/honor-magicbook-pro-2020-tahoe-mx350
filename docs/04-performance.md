# 04 · 性能：现在到了哪里，还能怎么优化

> 全部数字都是 2026-12-30 在本机 macOS 26.7.3 上实测。和 Windows 原生驱动没有做同一份跑分，下面的百分比是**按硬件规格与显示链路折算的估算**，不是包装成精确值的 benchmark。

## 1. 最终版实测（2026-12-30 18:11，重启后，1080p）

采样方法：读 `ioreg -r -c PG106Accel -d 1 -w0` 的 `PG106AccelStats`，间隔 4 s 取差，连续 3 次，见 `scripts/measure-fps.py`。

| 指标 | 3 次采样 |
|---|---|
| 合成帧率 | **24.6 / 22.1 / 21.9 fps** |
| `ram_wait`（等 GPU 合成完成标记） | 28.2 / 31.3 / 31.4 ms/帧 |
| `ram_copy`（CPU 拷到 RAM 扫描缓冲） | 3.1 / 3.4 / 3.3 ms/帧 |
| `dropped_*` / `stamp_timeouts` | 0 / 0 |
| `PS-nv-fault-count` | 0 |
| `PS-mclk-mhz` | 2502 MHz |
| NAFLL | 1442.812 MHz（启动日志 `locked 1442812 kHz OK`） |
| Vcore | 800 mV（`PS-vcore-uv=800000`） |
| GPU 温度 | 62 ℃ |
| `PS-pcie-link` | 1027 = Gen3 x4 |
| `PS-nv-switches` | 0（硬件通道切换，无软件切换） |
| `PS-nv-hw-channels-active` | 14（16 通道方案） |
| CPU | ~2.43 GHz（115% nominal），`CPU_Speed_Limit=100`，无 thermal warning，swap 0 |

**一个诚实的对比**：2026-12-30 16:18 左右、在 DSH Desktop Electron 正在占满一个 CPU 核时，采样只有 10–15 fps（`ram_wait` 49–56 ms）。18:11 系统较闲时是 22–25 fps。因此这两组数字的差别**不能全部归功于 gamma10**；gamma10 修的是锁屏 l10r 色偏，不影响桌面路径。能确定的是：`ram_wait` 仍是每帧的主要成本。

## 2. 相对 Windows 原生驱动，大概是百分之多少？

先给结论（**估算**）：

| 维度 | 相对 Windows 原生 NVIDIA 驱动 |
|---|---|
| CPU 算力 / 调度 | **≈ 90–100%**（同一颗 i5-10210U，x86 指令相同；实测频率/限频正常，无降频） |
| GPU 核心频率 | ≈ **98%**（1442.8 / 1468 MHz boost 上限） |
| GPU 显存带宽 | **≤ 约 70%**（此方案 `PS-mclk-mhz=2502`，上游给的理论 40.03 GB/s；MX350 Windows 规格 GDDR5 约 56 GB/s） |
| 2D 桌面合成（DSH/Electron 有负载时） | **约 37–42%**（22–25 fps 对 60 Hz = 60 fps 满值的 37–42%；Windows/iGPU 桌面能轻松 60 fps） |
| 2D 桌面合成（暂停 Electron 后轻量 CA 动画） | **约 88%**（平均 53 fps / 60；接近但不稳定 60）；全屏重画只有 13–27 fps |
| **日常桌面综合体感** | **约 35–40%**（DSH 负载下）；暂停 Electron 接近 60，但不算稳定 |
| 3D/Vulkan 游戏原始算力 | 未做跨平台同负载测试，**不给伪精确百分比**。硬件是同一颗 Pascal，但本机 NVK/Metal 翻译和 2 GB VRAM、软件显示路径都会限制它 |

为什么说“CPU 接近 100%”：本机 `powermetrics` 读到 2.43 GHz（约 115% of 1.6 GHz base），`pmset -g therm` 的 `CPU_Speed_Limit=100`、`CPU_Scheduler_Limit=100`，没有 thermal throttling。macOS 的 XNU 调度和 Windows 调度实现不同，但没有观察到 CPU 侧的明显损失。

为什么桌面只有约四成：**不是 GPU 没跑满**。16 通道 PFIFO 消除了软件 context switch（`PS-nv-switches=0`）；问题是 MX350 渲染出的画面要经过 `NVMTLDriver → libvulkan_nouveau → PascalGPU`，再由 `PG106Accel` 用 CPU 拷进 NMIntelFB 的 RAM 扫描缓冲，每帧在 `pgaWaitSurface` 上等 **25–39 ms（DSH 负载下；停掉 Electron 可到 12 ms）**，再加 **3.3 ms** 的 CPU copy。60 Hz 的帧预算只有 16.7 ms，负载下单这两项已经超过 30 ms。这是 architecture，不是能靠“换个调度器”或“拉频率”立刻解决的。

## 3. 调度方面现在是什么水平

- **GPU 调度**：`PascalGPU 0.46.3-v7.1.3` 的 16 通道硬件 PFIFO Runlist：WindowServer 独占 slot 0，每个 client 一个 ChID 2..16，每通道独立 2 MiB BAR1 slice；`PS-nv-switches=0`。这套调度本身是上游最强版本。
- **没有启用动态调频 governor**：`mx350-governor` 是 disabled 状态，NAFLL 固定 1442.812 MHz、800 mV。之前 `op=4 2200000/2600000 kHz` 返回 `0xe00002e2`（不支持/失败），所以保持禁用。固定频率只比最高 boost 低约 1.7%，主要损失是**空闲时无法降到 405 MHz**（功耗、温度、风扇）。
- **CPU 调度**：CPU_Speed_Limit=100、无降频；本机负载高时主要是 DSH Desktop 的 Electron 渲染进程（100%+ 核）与 WindowServer 30–39% 抢时间，不是系统调度出错。
- **锁屏/登录窗 fix 的副作用**：无。`l10r` 的 top-8 位转换比旧 `PgaXr10Lut` 更简单，不会更慢。

## 4. 还能不能更进一步？（按收益排序）

1. **最大的可优化空间：把 `ram_wait` 从 28–31 ms 往下压**（需要动上游 `PG106Accel`/NVMTL）。这是 35 ms/帧里的 80%。已试过但无效的方向：只改 `NVMTL_ASYNC_SURFACE_UPLOAD` / `reduceTransparency` 的短时间测试没有改善（后者已还原）；不要盲开会花屏的 `NVMTL_FETCH_COPY`。
2. **动态 governor**：目标是空闲降到 405 MHz、负载时提到 1468 MHz。上限收益 ~1.7% 频率，但能明显改善待机和发热；因为历史上 `op=4` 失败、且涉及电压曲线，本仓库不默认启用。可以另开 issue/实验。
3. **UI 效果取舍**（可选）：减少透明/动画、用静态壁纸、少开 Electron 窗口。前者需要重启或重新登录后见效；本机短测 4 秒内没变化，因此没有擅自留在用户配置里。
4. **内存/显存**：目前 16 GB 内存、swap 0；`PS-nv-vram-used-mb` 约 1.0–1.1 GB / 2 GB。关闭用不到的 GPU App（尤其是多个 Electron/浏览器进程）能给 WindowServer 留更多带宽和时间。实测关闭 OpenCode/System Settings 后 `IOAccelPascalBridge` client 从 16 降到 14，但没做受控 fps 提升实验。
5. **睡眠/唤醒**：历史方案 B 的可用性大洞；方案 A 在 dGPU `IOName`/`name=#display` spoof 与 `com.mx350.dgpu-wake-reset` 下睡眠已正常，见 docs/07。
6. **别做的事**：换回 iGPU（会失去 MX350）、乱写 `PgaXr10Lut`、开 `-ppostacr`、改 `nvmtl-allow.txt` 把 Chrome/微信放回（2 GB VRAM 会被挤爆）。

## 5. 怎么复测

```bash
python3 scripts/measure-fps.py            # 默认 3 次 × 4 秒
sudo pmset -g therm | tail -5             # CPU 限频
ioreg -r -c PascalGPU -d 1 -w0 | grep -E 'PS-(mclk-mhz|vcore-uv|temp-c|nv-fault-count)'
```

测量时需要屏幕有动态内容（正在拖动窗口/播放动画），否则 WindowServer 会按需合成，`flips` 很低，得不出有效 fps。**不要拿静止桌面的 flip 次数当性能。**

## 6. 追加：能不能到 60 帧？（2026-12-30 18:32 实验）

做了一个 CoreAnimation 小窗口动画（480×320，`CABasicAnimation` 重复，测试用，不在仓库）和一帧一画的 NSView 动画，读 `PG106AccelStats`：

| 场景 | fps | ram_wait | 说明 |
|---|---|---|---|
| CA 480×320 动画 + DSH Desktop Electron 正常运行时 | 12–25 | 34–39 ms | 受后台 Electron 抢占/合成负载影响 |
| 同上，但把 DSH Desktop 的所有 Helper 进程 `SIGSTOP` 暂停 | **40 / 78.7 / 39.7**（3×3s） | **12.0 ms** | 均值约 53 fps，接近但不稳定 60；`ram_copy` 3.4 ms |
| NSView 480×320 60Hz timer 动画 + DSH 暂停 | 20–35 | 15.2 ms | timer 自身只有 ~50 Hz tick，不能作为上限 |
| 全屏 1080p NSGradient 动画 + DSH 暂停 | 13–27 | 26–27 ms | 全屏每帧重画的 CPU 成本也很大 |

**结论（对本版本）：**
- **不能稳定 60 fps，更不是全场景 60**。GPU 没掉频、没 fault、没丢帧；瓶颈是每帧 `pgaWaitSurface` 等 12–30 ms + 3.4 ms copy，再叠加 Electron/全屏内容的 CPU 压力。
- **轻载窗口动画可以接近 60**：把 AI 聊天窗口的 Electron 进程暂停后，wait 降到 12 ms，平均约 53 fps，瓶颈贴近 16.7 ms 的 60 Hz 预算。官方 v6.22 的测试（900×620）是约 58.75 fps，也是同一量级。**要尝试 60，需要关掉/最小化 DSH Desktop、Chrome 等大量占用 CPU/GPU 的 Electron 窗口，而不是改系统设置。**
- 我们试过调高 WindowServer nice、调低 DSH nice，没有可测收益，已恢复所有优先级。`sysctl debug.nmintelfb_ram=2` 比 3 更差（15 vs 29 fps），已恢复 3。不要把这些当加速方案。
- 想要真正全场景 60，需要上游继续减少合成等待/实现更直接的扫描输出（例如零拷贝/驱动内合成），不在本次可得范围。

## 7. 为什么 iGPU 流畅，换了 MX350 反而掉帧？

**不是错觉，也不是“独显性能更差”**。这是两条完全不同的显示路径：

- **iGPU 模式**：Apple 的 Intel 图形驱动直接管理 UHD 630，WindowServer 的合成和显示扫描都走 Apple 验证过的直连路径（原生 Metal 加速）。帧在 16.7 ms 预算内完成，所以 60 Hz 桌面动画顺滑。
- **MX350 模式**：MX350 拿不到内屏的扫描输出，只能做**离屏渲染（render offload）**。
  1. WindowServer 用 NVMTL（Metal → Vulkan → NVK）在 MX350 上合成；
  2. `PG106Accel` 在 `pgaWaitSurface` 等待 GPU 把当前 surface 的 mark 标完（实测 12–39 ms）；
  3. 再用 CPU 把 1920×1080 的画面 **copy 3.4 ms** 到 `NMIntelFB` 的 RAM 扫描缓冲；
  4. 最后由 Intel 的 display pipe 送去 eDP。
  每帧都多了一次跨 GPU 同步和约 8.3 MB 的 memcpy，**不是硬件 zero-copy，也不是 MX350 直接驱动内屏**。

所以“用独显”对 3D/计算是加强，对 2D 桌面合成反而是减速：原来 iGPU 的 60 Hz 直连，变成了“MX350 渲染 + 等 GPU 标记 + CPU 拷贝 + Intel 点亮”。MX350 核心再快也绕不过这条桥。

### 日常桌面尽量接近 60 的实测结论

- 2026-12-30 20:22，DSH Desktop 在后台运行时（`WindowServer` 39.8% CPU、`DSH Desktop Helper` 39.5% CPU）：**17.9 fps**，`ram_wait` 24.9 ms。
- 把 DSH Desktop 的 Electron Helper 暂时 `SIGSTOP` 后：`ram_wait` 从 34–39 ms 降到 **12.0 ms**，480×320 CoreAnimation 动画 3 次采样为 **40 / 78.7 / 39.7 fps（平均约 53）**——接近、但**没有稳定 60**。
- 全屏 1080p 每帧重画更重，只有 13–27 fps。
- 降低到 960×540 试过：`ram_wait` 仍 34–37 ms，没有变快，反而出现 `dropped=21`，已切回 1920×1080。
- 调高 WindowServer nice（-10）+ 降低 DSH nice（20）：无可测收益，已全部还原。
- `debug.nmintelfb_ram=2`（双缓冲）比 3（三缓冲）更差（15 vs 29 fps），已恢复 3。

**想尽量接近 60，现实可做的：**

1. **关掉/退出 DSH Desktop、Chrome 等 Electron 窗口（至少最小化）**。本机最大的一块 CPU 是 DSH Desktop（一个 Helper 在空闲采样时仍约 40% CPU）。关闭它后 `ram_wait` 可到 12 ms，轻量动画约 53 fps；这是目前最有效的一件事。
2. 不要跑全屏每帧重画（例如全屏动态壁纸、全屏动画、视频花屏修补）；
3. 用当前静态 1080p 壁纸、减少透明/动画等（可试，但没有经过受控验证，不能保证 60）；
4. 如果**日常最在意 60 顺滑**：可以一直用 U 盘/内置的 `config.safe-igpu.plist` 的 iGPU 模式（`-wegnoegpu` + `SSDT-Disable-DGPU=True`），iGPU 是原生直连，桌面动画 60 顺滑；需要 MX350 的 3D/Metal 时再切回 MX350 配置。MX350 目前适合“需要独显计算/3D”而不是“日常桌面 60”。

**结论：MX350 的 2D 桌面在关闭 Electron 后台后可以接近 60（轻载均值约 53，`ram_wait` 12 ms），但现阶段不能稳定 60；iGPU 直连可以。若要全场景 60，需要上游做 zero-copy/驱动内合成，不在本仓库可修范围。** 麦克风与摄像头按要求不修，已在 README 和文档 01 标为不可用。


## 8. 2026-12-30 23:16：方案 A（iGPU 主渲染 + MX350 headless）的实测

当前推荐的 **方案 A** 不再用 MX350 画桌面：iGPU 的 `AppleIntelCFLGraphicsFramebuffer` 负责内屏和 WindowServer，`PG106Accel` 以 headless 模式只提供第二块 Metal 设备。

- 状态：`PG106AccelState = "Metal offered, headless"`、`PG106AccelDisplay = No`、`PG106AccelMode = "headless (pg106accel_display=0)"`、`PG106AccelStats.flips=0`；
- `log show` 中 WindowServer 被 allowlist 拦截：`NVMTLDriver: denied by list: no device for WindowServer`；玻璃效果恢复，WindowServer 约 20% CPU；
- `MTLCopyAllDevices()` 返回 2 个设备：`Intel(R) UHD Graphics 630`（lowPower，默认）与 `NVIDIA GeForce MX350 (PascalGPU) (NVMTL over … (NVK GP107))`；`MTLCreateSystemDefaultDevice()` 返回 Intel；
- 用 Swift + Metal 在两者上跑相同 compute kernel，**结果都正确，但 MX350 更慢**：

| 负载 | Intel UHD 630 | MX350 (NVMTL) |
|---|---:|---:|
| 8M 元素 ×16 次 FMA | 8.46 ms | 22.31 ms |
| 2M 元素 ×512 次 FMA | 12.78 ms | 46.44 ms |

（Wall time，8/4 次迭代均值；两个设备都通过 `c[12345]` 结果校验。MX350 上的 `gpuStartTime/gpuEndTime` 为 0，故用墙钟。）

结论：**方案 A 是当前最稳的“利用独显”方式**：它不再伤害桌面 60fps，但当前 NVK/NVMTL 路径的 MX350 算力不适合当通用加速器；只有支持 `MTLCopyAllDevices()` 的特定应用显式选它时才有意义。曾尝试让 WindowServer 也走 NVMTL → 登录界面在 `CA::OGL::Context::push_surface` 断言中崩溃循环；不要这么做。也不要为了方案 A 给 iGPU 设 `class-code`（会失去 AppleIntel framebuffer，回退软件合成）。完整对比/切换见 [07-two-solutions.md](07-two-solutions.md)。
