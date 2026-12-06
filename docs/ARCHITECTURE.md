# 系统架构

WiFi 状态变化 → Android `ConnectivityService` 日志事件 → `logcat` 底层过滤管道 → `service.sh` 状态机比对 → FlClash `QuickActionActivity` 独立启停 Intent。

生产代码位于 `module/`，采用纯 Android `/system/bin/sh`（mksh）与静态单文件 WebUI，不依赖额外运行时或 Hook 框架。

| 组件 | 源码 | 职责与边界 |
| --- | --- | --- |
| 守护监听 | `module/service.sh` | 开机等待 `sys.boot_completed=1`，通过 `logcat -b main -T 1 -s ConnectivityService:D -e ...` 阻塞监听 WiFi 连断事件；防抖并比对 `LAST_STATE`、`HOME_SSIDS` 与 `/sys/class/net/tun*` |
| 静默控制 | `module/service.sh` | 仅向显式组件 `com.follow.clash/.QuickActionActivity` 发送 `START` / `STOP` Intent，避免隐式 Intent 劫持与磁贴状态反转 |
| 安全配置 | `module/service.sh`、`module/webroot/index.html` | 使用纯文本键值解析读取 `config.conf`（不执行 `source`），SSID 拆分时禁用通配符展开（`set -f`），WebUI 通过单引号安全转义与原子替换写入配置 |
| 安装与升级 | `module/customize.sh` | 检测 `/data/adb/modules/auto_flclash_wifi/config.conf`，覆盖安装时保留用户 WiFi 配置并修正脚本权限 |
| 快捷操作 | `module/action.sh` | 供 SukiSU / KernelSU 模块页 Action 按钮调用，重载监听守护进程并回显当前 WiFi、PID、VPN 状态与最近日志 |
| 管理界面 | `module/webroot/index.html` | 通过 KernelSU / SukiSU `ksu.exec` 接口读写 `config.conf`、手动触发启停与查看/清空运行日志 |
| 模块元信息 | `module/module.prop` | 维护模块 ID（`auto_flclash_wifi`）、SemVer 版本号与 `versionCode` |

## 设计约束与回退

- **空配置保护**：`HOME_SSIDS` 为空时自动跳过状态切换，不误启停 VPN。
- **不干扰手动操作**：仅在 `home` 与 `away` 状态切换瞬间触发一次 Intent，同一状态下用户手动开关 FlClash 不会被强行覆盖。
- **避免管道块缓冲**：实测 Android `iproute2` 的 `ip monitor addr` 在重定向到管道时会触发 4 KB 缓冲导致事件延迟，因此改用行缓冲的 `logcat` 过滤流。
- **进程防重复与防误杀**：PID 记录于内存路径 `/dev/.auto_flclash_wifi.pid`（重启自动清空），每次重载清理旧进程前校验 `/proc/$PID/cmdline` 归属本模块，避免 PID 复用误杀。
