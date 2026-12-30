# 04 · 性能：现在到了哪里，还能怎么优化

> 全部数字都是 2026-12-30 在本机 macOS 26.7.3 上实测。和 Windows 原生驱动没有做同一份跑分，下面的百分比是**按硬件规格与显示链路折算的估算**，不是包装成精确值的 benchmark。

## 1. 最终版实测（18:11，重启后，1080p）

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

**一个诚实的对比**：同一天 16:18 左右、在 DSH Desktop Electron 正在占满一个 CPU 核时，采样只有 10–15 fps（`ram_wait` 49–56 ms）。18:11 系统较闲时是 22–25 fps。因此这两组数字的差别**不能全部归功于 gamma10**；gamma10 修的是锁屏 l10r 色偏，不影响桌面路径。能确定的是：`ram_wait` 仍是每帧的主要成本。

## 2. 相对 Windows 原生驱动，大概是百分之多少？

先给结论（**估算**）：

| 维度 | 相对 Windows 原生 NVIDIA 驱动 |
|---|---|
| CPU 算力 / 调度 | **≈ 90–100%**（同一颗 i5-10210U，x86 指令相同；实测频率/限频正常，无降频） |
| GPU 核心频率 | ≈ **98%**（1442.8 / 1468 MHz boost 上限） |
| GPU 显存带宽 | **≤ 约 70%**（此方案 `PS-mclk-mhz=2502`，上游给的理论 40.03 GB/s；MX350 Windows 规格 GDDR5 约 56 GB/s） |
| 2D 桌面合成 | **约 37–42%**（22–25 fps 对 60 Hz = 60 fps 满值的 37–42%；Windows 桌面能轻松 60 fps） |
| **日常桌面综合体感** | **约 35–40%** |
| 3D/Vulkan 游戏原始算力 | 未做跨平台同负载测试，**不给伪精确百分比**。硬件是同一颗 Pascal，但本机 NVK/Metal 翻译和 2 GB VRAM、软件显示路径都会限制它 |

为什么说“CPU 接近 100%”：本机 `powermetrics` 读到 2.43 GHz（约 115% of 1.6 GHz base），`pmset -g therm` 的 `CPU_Speed_Limit=100`、`CPU_Scheduler_Limit=100`，没有 thermal throttling。macOS 的 XNU 调度和 Windows 调度实现不同，但没有观察到 CPU 侧的明显损失。

为什么桌面只有约四成：**不是 GPU 没跑满**。16 通道 PFIFO 消除了软件 context switch（`PS-nv-switches=0`）；问题是 MX350 渲染出的画面要经过 `NVMTLDriver → libvulkan_nouveau → PascalGPU`，再由 `PG106Accel` 用 CPU 拷进 NMIntelFB 的 RAM 扫描缓冲，每帧在 `pgaWaitSurface` 上等 **28–31 ms**，再加 **3.3 ms** 的 CPU copy。60 Hz 的帧预算只有 16.7 ms，单这两项已经 32–35 ms。这是 architecture，不是能靠“换个调度器”或“拉频率”立刻解决的。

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
5. **睡眠/唤醒**：不是性能，是可用性的大洞；仍待移植更完整的 Intel display S3 恢复。
6. **别做的事**：换回 iGPU（会失去 MX350）、乱写 `PgaXr10Lut`、开 `-ppostacr`、改 `nvmtl-allow.txt` 把 Chrome/微信放回（2 GB VRAM 会被挤爆）。

## 5. 怎么复测

```bash
python3 scripts/measure-fps.py            # 默认 3 次 × 4 秒
sudo pmset -g therm | tail -5             # CPU 限频
ioreg -r -c PascalGPU -d 1 -w0 | grep -E 'PS-(mclk-mhz|vcore-uv|temp-c|nv-fault-count)'
```

测量时需要屏幕有动态内容（正在拖动窗口/播放动画），否则 WindowServer 会按需合成，`flips` 很低，得不出有效 fps。**不要拿静止桌面的 flip 次数当性能。**
