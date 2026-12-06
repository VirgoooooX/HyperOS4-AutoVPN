# 更新记录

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
