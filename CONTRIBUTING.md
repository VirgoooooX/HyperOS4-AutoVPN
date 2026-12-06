# 开发说明

本地开发与校验需要 Python 3.10+；如在 Windows 下维护，请保持 `module/` 内全部文件为 UTF-8（无 BOM）和 LF 换行符（仓库已通过 `.gitattributes` 约束）。

    python verification/verify.py
    python tools/release/prepare.py local

Windows 快捷构建与 ADB 推送：

    .\tools\build.ps1 -Push

实机验证步骤参见 [verification/README.md](verification/README.md)，不得用静态校验通过替代真机 WiFi 切换验收。

遵守 [AGENTS.md](AGENTS.md)，保留 GPL-3.0 协议。不要向仓库提交个人 WiFi SSID、设备日志、构建产物 ZIP 或本地实验数据；本地测试资料统一放在 `local-research/` 或 `local-config/`（均已加入 `.gitignore`）。
