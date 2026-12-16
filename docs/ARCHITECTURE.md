# 系统架构

WiFi 状态变化 → Android `ConnectivityService` 日志事件 → `logcat` 底层过滤管道 → `service.sh` 状态机比对 → FlClash `QuickActionActivity` 独立启停 Intent。

生产代码位于 `module/`，采用纯 Android `/system/bin/sh`（mksh）与静态单文件 WebUI，不依赖额外运行时或 Hook 框架。

| 组件 | 源码 | 职责与边界 |
| --- | --- | --- |
| 守护监听 | `module/service.sh` | 开机等待 `sys.boot_completed=1`，通过 `logcat -b main -T 1 -s ConnectivityService:D -e ...` 阻塞监听 WiFi 连断事件；采用可取消后台定时器实现非对称缓冲防抖（`AWAY_DELAY` / `HOME_DELAY`），到点二次复核 `get_ssid` 后比对 `/dev/.auto_flclash_wifi.state` 与 `/sys/class/net/tun*` |
| 静默控制 | `module/service.sh` | 仅向显式组件 `com.follow.clash/.QuickActionActivity` 发送 `START` / `STOP` Intent，避免隐式 Intent 劫持与磁贴状态反转 |
| 安全配置 | `module/service.sh`、`module/action.sh`、`module/webroot/index.html` | 使用纯文本键值解析读取 `config.conf`（不执行 `source`），SSID 拆分时禁用通配符展开（`set -f`），缓冲秒数强制校验为 `0..600` 整数；WebUI 通过单引号安全转义与原子替换写入配置 |
| 安装与升级 | `module/customize.sh` | 检测 `/data/adb/modules/auto_flclash_wifi/config.conf`，覆盖安装时保留用户 WiFi 配置并修正脚本权限；缺失新配置项时运行期自动回退默认值 |
| 在线热更新 | `module/update.sh` | 供 WebUI 调用，支持 `ZIP + SHA256SUMS.txt` 主路径与 GitHub Raw + Blob SHA-1 回退路径；在 `/dev/.auto_flclash_wifi_update` 暂存校验模块 ID、版本、必需文件与 `sh -n` 语法后原子替换文件（保留 `config.conf` 与日志）并重载 `service.sh` |
| 快捷操作 | `module/action.sh` | 供 SukiSU / KernelSU 模块页 Action 按钮调用，重载监听守护进程并回显当前 WiFi、PID、VPN 状态、缓冲设置与最近日志 |
| 管理界面 | `module/webroot/index.html` | 通过 KernelSU / SukiSU `ksu.exec` 接口读写 `config.conf`（含离开/回家缓冲秒数）、检查 GitHub Release 与一键热更新、手动触发启停与查看/清空运行日志 |
| 模块元信息 | `module/module.prop` | 维护模块 ID（`auto_flclash_wifi`）、SemVer 版本号、`versionCode` 与 SukiSU 原生更新清单 `updateJson` |

## 设计约束与回退

- **空配置保护**：`HOME_SSIDS` 为空时自动跳过状态切换，不误启停 VPN。
- **非对称可取消防抖**：断开/连接事件不阻塞 `logcat` 管道，而是取消前序倒计时并启动带代次标识（`/dev/.auto_flclash_wifi.gen`）的后台定时任务；缓冲期内 WiFi 恢复即自动取消切换，开机首次同步与 WebUI 保存配置跳过缓冲即时生效。
- **不干扰手动操作**：仅在 `home` 与 `away` 状态确认切换瞬间触发一次 Intent，状态落盘于 `/dev/.auto_flclash_wifi.state`，同一状态下用户手动开关 FlClash 不会被强行覆盖。
- **避免管道块缓冲**：实测 Android `iproute2` 的 `ip monitor addr` 在重定向到管道时会触发 4 KB 缓冲导致事件延迟，因此改用行缓冲的 `logcat` 过滤流。
- **进程防重复与防误杀**：守护进程与定时器 PID 分别记录于 `/dev/.auto_flclash_wifi.pid` 与 `/dev/.auto_flclash_wifi.timer.pid`（重启自动清空），每次清理旧进程前校验 `/proc/$PID/cmdline` 归属本模块，避免 PID 复用误杀。
