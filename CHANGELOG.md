# 更新记录

## 1.2.0

- 新增非对称缓冲防抖机制：`AWAY_DELAY`（默认 `15` 秒）防止 WiFi 闪断、双频/Mesh 漫游误开 VPN，`HOME_DELAY`（默认 `3` 秒）防止路过短暂蹭网误关 VPN；两者均支持设为 `0` 退回立即切换。
- 改用可取消后台定时器（配合代次标识与二次复核）替代主循环直接 `sleep`，不阻塞 `logcat` 事件流；缓冲期内 WiFi 恢复即自动取消待执行切换并输出明确日志。
- 已生效状态落盘至 `/dev/.auto_flclash_wifi.state`，保持“手动优先”且开机首次同步、WebUI 保存配置与 Action 重载仍即时生效。
- SukiSU / KernelSU WebUI 新增「离开缓冲（秒）」与「回家缓冲（秒）」配置项；`action.sh` 同步回显当前缓冲设置；旧版 `config.conf` 覆盖升级自动回退默认值。

## 1.1.0

- 将事件监听从 `ip monitor addr` 切换为 `logcat -b main -T 1 -s ConnectivityService:D` 配合 `-e` 底层正则过滤，解决部分 Android `iproute2` 管道 4 KB 块缓冲导致无法实时触发的问题。
- 安全加固：移除 `config.conf` 的 `source` 加载，改为纯键值解析与 WebUI 单引号安全转义；绑定显式 FlClash 组件（`com.follow.clash/.QuickActionActivity`）；PID 文件迁至 `/dev/.auto_flclash_wifi.pid` 并在清理前校验 `/proc/$PID/cmdline`；SSID 拆分禁用通配符展开（`set -f`）。
- 新增未配置 `HOME_SSIDS` 时的安全保护，避免首次安装未填 WiFi 前误触发开启 VPN。
- 仓库默认 `config.conf` 与 WebUI 占位提示脱敏，移除个人 WiFi 名称；升级安装继续通过 `customize.sh` 自动保留已有配置。
- 重载服务时同步清理旧 `logcat` 监听进程，防止进程残留与重复触发。
- 修复 WebUI 日志卡片「清空」按钮窄屏竖排换行问题。
- 规范工程目录结构，新增 `verification/` 校验脚本、`tools/release/prepare.py` 跨平台打包与 GitHub Actions CI / Release 工作流。

## 1.0.0

- 首个 SukiSU / KernelSU / Magisk 可刷入模块版本（模块 ID：`auto_flclash_wifi`）。
- 改用 FlClash 原生独立启停 Intent（`com.follow.clash.action.START` / `STOP`），替代 HyperOS 下无响应的 `cmd statusbar click-tile`。
- 内置 SukiSU WebUI 与 `action.sh` 快捷重载脚本。
