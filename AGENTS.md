# Project rules

- HyperOS4-AutoVPN is an independently maintained Root module (SukiSU / KernelSU / Magisk) for HyperOS 4. Preserve GPL-3.0 licensing.
- Keep the module zero-polling and lightweight: listen to system events (`logcat` filtered on `ConnectivityService`) rather than polling loops or heavy background apps.
- Always use explicit FlClash intents (`com.follow.clash.action.START` and `com.follow.clash.action.STOP`) rather than stateful toggle actions (`click-tile` or `TOGGLE`) to prevent state inversion.
- Keep module ID `auto_flclash_wifi` stable in `module/module.prop` so in-place upgrades preserve `/data/adb/modules/auto_flclash_wifi/config.conf`.
- Never commit personal WiFi SSIDs, private device logs, credentials, or generated release ZIPs into Git. Default `module/config.conf` must ship with `HOME_SSIDS=""`, and `service.sh` must safely no-op when `HOME_SSIDS` is empty.
- All files under `module/` must use UTF-8 without BOM and LF line endings. Shell scripts must target POSIX `/system/bin/sh` (Android mksh compatible) and pass `verification/verify.py`.
- Distinguish static verification from real-device verification. Validate WiFi disconnect/reconnect transitions on a real USB-connected phone without manually clicking Action during the test.

## Repository layout
- Production module source: `module/` (`module.prop`, `customize.sh`, `config.conf`, `service.sh`, `action.sh`, `webroot/index.html`).
- Automated static checks: `verification/verify.py`.
- Build and release tooling: `tools/release/prepare.py` and `tools/build.ps1`.
- Current maintained documentation: `docs/` (`ARCHITECTURE.md`, `RELEASING.md`, `README.md`, `releases/<version>.md`).
- Local-only artifacts (`dist/`, `local-config/`, `local-research/`) stay untracked.
- Push only to `origin` (`VirgoooooX/HyperOS4-AutoVPN`).
- Release: push a `v<semver>` tag only with explicit maintainer approval; manual `release.yml` workflow dispatch defaults to `publish=false`. See `docs/RELEASING.md`.
