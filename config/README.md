# config/ 文件说明

| 文件 | 用途 |
|---|---|
| `config.template.plist` | 本机 MX350 最终 OpenCore 配置（已脱敏：Serial/MLB/SystemUUID/ROM 为占位符） |
| `config.safe-igpu.template.plist` | U 盘保留的 iGPU 安全回退配置模板（同样已脱敏） |
| `boot-args.txt` | 最终实际生效的 boot-args |
| `nvrm610.conf` | `/Library/GPUBundles/nvrm610.conf` 最终值 |
| `nvmtl-allow.txt` | `/Library/GPUBundles/nvmtl-allow.txt` 最终值 |
| `launchdaemons/com.mx350.sleepguard.plist` | 防睡眠守护（RunAtLoad + 每 300s `pmset -a disablesleep 1`） |
| `launchdaemons/com.mx350.lockwallpaper-guard.plist` | 把 4K 锁屏快照降回 1080p 的守护 |
| `usr_local_sbin/mx350-lockwallpaper-guard.sh` | 上面守护调用的脚本 |

**配置模板不是即插即用**：先把你的 SMBIOS 的 `SystemSerialNumber/MLB/SystemUUID/ROM` 用 GenSMBIOS 生成/填好，再 `ocvalidate` 检查；`SystemProductName` 保持 `MacBookPro16,1`。`config.safe-igpu.template.plist` 中的 boot-args 有 `-wegnoegpu`，且不加载 PascalGPU，仅用于从 U 盘启动 iGPU 恢复。

所有文件复制到 `/Library/...` 前请对照 docs/02 确认路径与权限(root:wheel)。
