# 发布流程

正式模块 ID：`auto_flclash_wifi`；仓库名称：`HyperOS4-AutoVPN`；版本号遵循 SemVer（`module/module.prop` 中 `version=vX.Y.Z`，对应 Git Tag `vX.Y.Z`）。

- **Module CI（`.github/workflows/ci.yml`）**：在 `main` 推送、PR 及手动触发时运行，执行 `verification/verify.py`、Shell 语法检查（`sh -n` / `shellcheck`）并构建测试 ZIP 上传为 Artifact。
- **Release（`.github/workflows/release.yml`）**：推送 `v<semver>` Tag 自动触发；校验 Tag 指向的提交位于 `main` 分支、版本号与 `module/module.prop` 一致、静态校验全部通过；带 `-` 后缀的 Tag 自动标记为 Pre-release。
- **手动排演**：`workflow_dispatch` 默认 `publish=false`，可在推 Tag 前进行完整构建与产物校验排演；`publish=true` 仅用于已存在 Tag 的发布恢复，不会自动创建 Tag，也不会覆盖已有 Release。
- **发布产物**：`HyperOS4-AutoVPN-<version>.zip`、`SHA256SUMS.txt`、`build-info.json`、`update.json`、`RELEASE_NOTES.md`；Release Notes 读取对应的 `docs/releases/<version>.md`，`update.json` 供 SukiSU / KernelSU 原生更新与 WebUI 检查更新使用。

示例：

    # 1. 本地校验与打包测试
    python verification/verify.py
    python tools/release/prepare.py local

    # 2. 云端排演（不发布）
    gh workflow run release.yml --ref main -f tag=v1.1.0 -f revision=<FULL_SHA> -f publish=false

    # 3. 确认实机验收通过后推送 Tag 正式发布
    git tag v1.1.0
    git push origin refs/tags/v1.1.0

云端校验通过不等同于实机生效，正式推 Tag 前应完成真机刷入、重启自启与 WiFi 断连实测。
