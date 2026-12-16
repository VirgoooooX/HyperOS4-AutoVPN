# AutoVPN for HyperOS 4

面向 HyperOS 4（Xiaomi 17 Pro Max / SukiSU / KernelSU / Magisk）的 WiFi 感知静默切换 FlClash Root 模块。

AutoVPN 通过监听系统 `ConnectivityService` 网络状态事件，在连接家里 WiFi 时后台静默关闭 FlClash，断开家里 WiFi 后后台静默开启 FlClash，避免常驻自动化 App 或定时轮询带来的内存与功耗开销。

当前版本：**1.3.0**（Build 4）。已在 Xiaomi 17 Pro Max（HyperOS 4 / SukiSU）上验证原生 Intent 静默启停与 `logcat` 实时事件流；长期待机功耗及不同 ROM / FlClash 版本的兼容性仍需持续观察。

## 核心功能

| 功能 | 说明 |
| --- | --- |
| 零轮询事件监听 | 基于 `logcat -b main -s ConnectivityService:D` 底层正则过滤，闲置阻塞挂起 |
| 非对称缓冲防抖 | 离开（默认 15s）与回家（默认 3s）独立缓冲，闪断/漫游恢复自动取消切换，支持填 `0` 立即切换 |
| 原生静默启停 | 直接调用 FlClash 独立 Intent（`START` / `STOP`），不弹界面、无磁贴状态反转 |
| 多 WiFi 支持 | 支持配置多个家里 WiFi（英文逗号分隔），未配置时默认安全跳过不误切 |
| SukiSU / KSU WebUI | 内置单文件 WebUI，可视化查看状态、编辑 SSID 与缓冲秒数、检查更新、手动测试与查看日志 |
| 双模式在线更新 | 支持 SukiSU / KernelSU 模块页原生 `updateJson` 更新提示，以及 WebUI 一键热更新（校验完整后原子覆盖并重载，无需重启、保留配置） |
| Action 快捷重载 | 支持在模块管理页点击操作按钮一键重载守护进程并输出当前诊断信息 |
| 升级保留配置 | 覆盖刷入或热更新时自动保留原有 `config.conf`，无需重复填写 WiFi |

不修改 FlClash 内部配置或节点规则，不关闭系统省电与 Doze 机制，不依赖无障碍服务或常驻第三方自动化 App。

## 安装与使用

1. 从 Releases 下载 `HyperOS4-AutoVPN-<version>.zip`（或本地构建生成）。
2. 打开 **SukiSU / KernelSU / Magisk** → **模块** → **从本地安装**，选择 ZIP 包刷入。
3. 正常重启手机使 `service.sh` 开机自启。
4. 在 SukiSU / KernelSU 模块页点击 **WebUI**（或编辑 `/data/adb/modules/auto_flclash_wifi/config.conf`），填入家里 WiFi 名称并保存。
5. 开关手机 WiFi 实测状态栏 VPN 图标是否随连断自动静默切换，并通过 WebUI 日志确认自动触发。

不承诺所有 Android ROM、Root 管理器或 FlClash 分支版本均兼容 `ConnectivityService` 日志格式或 `QuickActionActivity` Intent；若出现异常，可在 WebUI 关闭自动切换或停用模块并重启。

## 构建与验证

需要 Python 3.10+（Linux / macOS / Windows 通用），可选安装 `shellcheck` 做额外 Shell 静态检查。

    python verification/verify.py
    python tools/release/prepare.py local

Windows 下也可直接使用封装脚本打包并可选推送到 USB 连接的手机：

    .\tools\build.ps1
    .\tools\build.ps1 -Push

构建产物位于 `dist/`。详细校验项与实机验收清单见 [verification/README.md](verification/README.md)。

## 目录

| 路径 | 用途 |
| --- | --- |
| `module/` | 可刷入 Root 模块源码（Shell 守护脚本、安装脚本、WebUI） |
| `verification/` | 模块元数据、换行符、Shell 语法与打包完整性校验 |
| `tools/` | 跨平台构建与受控发布脚本 |
| `docs/` | 当前系统架构、发布流程与版本说明 |
| `.github/` | CI 校验与 Tag 触发的受控发布工作流 |

个人 WiFi 配置、设备日志、构建产物 ZIP 及本地实验数据不进入 Git。

## 文档

- [系统架构](docs/ARCHITECTURE.md)
- [文档索引](docs/README.md)
- [发布流程](docs/RELEASING.md)
- [开发说明](CONTRIBUTING.md)
- [验证入口](verification/README.md)
- [更新记录](CHANGELOG.md)

## License

[GPL-3.0](LICENSE)。
