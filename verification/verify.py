"""Static verification for HyperOS4-AutoVPN Root module."""
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MODULE_DIR = ROOT / "module"
EXPECTED_ID = "auto_flclash_wifi"
EXPECTED_REPO = "VirgoooooX/HyperOS4-AutoVPN"
REQUIRED_FILES = [
    "module.prop",
    "customize.sh",
    "config.conf",
    "service.sh",
    "action.sh",
    "update.sh",
    "webroot/index.html",
]
SHELL_FILES = ["customize.sh", "service.sh", "action.sh", "update.sh"]


def require(condition, message):
    if not condition:
        raise SystemExit(f"VERIFY FAILED: {message}")


def parse_module_prop():
    prop_path = MODULE_DIR / "module.prop"
    require(prop_path.is_file(), "Missing module/module.prop")
    data = {}
    for line in prop_path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        require("=" in line, f"Malformed module.prop line: {line}")
        k, v = line.split("=", 1)
        data[k.strip()] = v.strip()
    for key in ("id", "name", "version", "versionCode", "author", "description", "updateJson"):
        require(data.get(key), f"Missing or empty module.prop field: {key}")
    require(data["id"] == EXPECTED_ID, f"Expected module id={EXPECTED_ID}, got {data['id']}")
    expected_update_json = "https://" + "github.com/" + EXPECTED_REPO + "/releases/latest/download/update.json"
    require(
        data["updateJson"] == expected_update_json,
        f"Unexpected updateJson in module.prop: {data['updateJson']}",
    )
    require(
        re.fullmatch(r"v\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?", data["version"]),
        f"Invalid SemVer version in module.prop: {data['version']}",
    )
    require(
        data["versionCode"].isdigit() and int(data["versionCode"]) > 0,
        f"Invalid versionCode in module.prop: {data['versionCode']}",
    )
    return data


def check_encoding_and_eol():
    for path in sorted(MODULE_DIR.rglob("*")):
        if not path.is_file():
            continue
        raw = path.read_bytes()
        rel = path.relative_to(ROOT)
        require(not raw.startswith(b"\xef\xbb\xbf"), f"UTF-8 BOM forbidden: {rel}")
        require(b"\r\n" not in raw and b"\r" not in raw, f"CRLF/CR line ending forbidden: {rel}")
        try:
            raw.decode("utf-8")
        except UnicodeDecodeError as exc:
            raise SystemExit(f"VERIFY FAILED: Invalid UTF-8 in {rel}: {exc}")


def check_shell_scripts():
    for rel in SHELL_FILES:
        path = MODULE_DIR / rel
        first_line = path.read_text(encoding="utf-8").splitlines()[0]
        require(first_line == "#!/system/bin/sh", f"Unexpected shebang in module/{rel}: {first_line}")

    if sys.platform != "win32" and shutil.which("sh"):
        for rel in SHELL_FILES:
            path = MODULE_DIR / rel
            res = subprocess.run(["sh", "-n", str(path)], capture_output=True, text=True)
            require(res.returncode == 0, f"sh -n failed for module/{rel}: {res.stderr.strip()}")


def check_consistency_and_sanitization(prop):
    mod_id = prop["id"]
    customize = (MODULE_DIR / "customize.sh").read_text(encoding="utf-8")
    require(f'MODID="{mod_id}"' in customize, "customize.sh MODID does not match module.prop id")
    require('update.sh' in customize, "customize.sh must set permissions for update.sh")

    webui = (MODULE_DIR / "webroot/index.html").read_text(encoding="utf-8")
    require(
        f"/data/adb/modules/{mod_id}" in webui,
        "webroot/index.html MODDIR does not match module.prop id",
    )
    require(
        f"REPO = '{EXPECTED_REPO}'" in webui,
        "webroot/index.html REPO does not match EXPECTED_REPO",
    )

    updater = (MODULE_DIR / "update.sh").read_text(encoding="utf-8")
    require(f'MODID="{mod_id}"' in updater, "update.sh MODID does not match module.prop id")
    require(f'REPO="{EXPECTED_REPO}"' in updater, "update.sh REPO does not match EXPECTED_REPO")

    config = (MODULE_DIR / "config.conf").read_text(encoding="utf-8")
    m = re.search(r'(?m)^HOME_SSIDS="(.*)"$', config)
    require(m is not None, "module/config.conf missing HOME_SSIDS definition")
    require(m.group(1) == "", "module/config.conf must ship with empty HOME_SSIDS=\"\" in Git")
    for delay_key in ("AWAY_DELAY", "HOME_DELAY"):
        dm = re.search(rf'(?m)^{delay_key}="(\d+)"$', config)
        require(dm is not None, f"module/config.conf missing numeric {delay_key} definition")
        require(0 <= int(dm.group(1)) <= 600, f"module/config.conf {delay_key} out of range 0..600")

    service = (MODULE_DIR / "service.sh").read_text(encoding="utf-8")
    action = (MODULE_DIR / "action.sh").read_text(encoding="utf-8")
    require(
        '. "$CONF"' not in service
        and '. "$CONF"' not in action
        and '. "$CONF"' not in updater
        and '. "${MODDIR}/config.conf"' not in webui,
        "Sourcing config.conf is forbidden; use key-value parsing",
    )
    require('com.follow.clash/.QuickActionActivity' in service and 'com.follow.clash/.QuickActionActivity' in webui,
            "Explicit FlClash component (-n com.follow.clash/.QuickActionActivity) is required")


def main():
    for rel in REQUIRED_FILES:
        require((MODULE_DIR / rel).is_file(), f"Missing required file: module/{rel}")
    check_encoding_and_eol()
    prop = parse_module_prop()
    check_shell_scripts()
    check_consistency_and_sanitization(prop)
    print(f"VERIFY OK: {prop['id']} {prop['version']} (versionCode={prop['versionCode']})")


if __name__ == "__main__":
    main()
