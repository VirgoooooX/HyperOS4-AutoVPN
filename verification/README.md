# 验证入口

## 静态校验

本地与 GitHub Actions CI 使用同一校验脚本：

    python verification/verify.py

校验内容包括：

- `module/` 必需文件完整性（`module.prop`、`customize.sh`、`config.conf`、`service.sh`、`action.sh`、`update.sh`、`webroot/index.html`）。
- `module.prop` 身份（`id=auto_flclash_wifi`）、SemVer 版本格式、`versionCode` 与 `updateJson` 合法性。
- `module/` 下全部文件为 UTF-8（无 BOM）且仅使用 LF 换行符。
- Shell 脚本 Shebang（`#!/system/bin/sh`）及 POSIX `sh -n` 语法检查（Linux / macOS / CI 环境自动执行）。
- `customize.sh`、`update.sh` 与 `webroot/index.html` 中的模块路径及仓库标识一致。
- 仓库默认 `module/config.conf` 不包含个人 WiFi SSID（`HOME_SSIDS=""`），且 `AWAY_DELAY` / `HOME_DELAY` 位于 `0..600`。

## 实机验收清单

静态校验通过不等于真机生效，发布前需在 USB 连接的测试机上完成：

1. 刷入本地生成的 ZIP 并正常重启手机。
2. 打开 SukiSU WebUI 确认「后台监听状态」显示运行中，且首条日志包含 `监听服务启动`。
3. 在不手动点击 Action 按钮的情况下，手动关闭手机 WiFi 等待 2~3 秒，确认状态栏 VPN 图标自动静默亮起且不弹 FlClash 界面。
4. 重新连接家里 WiFi 等待 2~3 秒，确认状态栏 VPN 图标自动静默关闭，且 WebUI 日志记录了两次自动切换事件。
5. 覆盖安装新版 ZIP 后确认原有 `config.conf` 中的 WiFi 配置被完整保留。
