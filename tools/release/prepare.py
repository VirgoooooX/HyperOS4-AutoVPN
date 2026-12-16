"""Verify module metadata and build deterministic release/local ZIP packages."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
MODULE_DIR = ROOT / "module"
sys.path.insert(0, str(ROOT / "verification"))
import verify  # noqa: E402


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def run_verify():
    verify.main()
    return verify.parse_module_prop()


def build_zip(out_zip: Path):
    out_zip.parent.mkdir(parents=True, exist_ok=True)
    if out_zip.exists():
        out_zip.unlink()
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for path in sorted(MODULE_DIR.rglob("*")):
            if not path.is_file():
                continue
            rel = path.relative_to(MODULE_DIR).as_posix()
            info = zipfile.ZipInfo(rel, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            mode = 0o755 if rel.endswith(".sh") else 0o644
            info.external_attr = (0o100000 | mode) << 16
            zf.writestr(info, path.read_bytes())
    return out_zip


def cmd_local():
    prop = run_verify()
    version = prop["version"].lstrip("v")
    out_zip = ROOT / "dist" / f"HyperOS4-AutoVPN-v{version}.zip"
    build_zip(out_zip)
    sha = hashlib.sha256(out_zip.read_bytes()).hexdigest()
    print(f"Built: {out_zip}")
    print(f"SHA-256: {sha}")


def cmd_source():
    prop = run_verify()
    tag = os.environ["TAG"]
    publish = os.environ.get("PUBLISH", "false") == "true"
    require(re.fullmatch(r"v\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?", tag), "Invalid tag format")
    require(tag == prop["version"], f"Tag ({tag}) and module.prop version ({prop['version']}) differ")
    print(f"Source OK: {prop['id']} {prop['version']} ({prop['versionCode']}); publish={publish}")
    return prop


def cmd_package():
    prop = cmd_source()
    tag = os.environ["TAG"]
    publish = os.environ.get("PUBLISH", "false") == "true"
    prerelease = os.environ.get("PRERELEASE", "false") == "true"
    revision = os.environ["REVISION"]
    actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    require(actual == revision, "Checked-out revision mismatch")

    version = tag.lstrip("v")
    out_dir = ROOT / "dist" / "release"
    out_dir.mkdir(parents=True, exist_ok=True)
    name = f"HyperOS4-AutoVPN-v{version}.zip" if publish else f"HyperOS4-AutoVPN-v{version}-REHEARSAL.zip"
    zip_path = build_zip(out_dir / name)

    sha = hashlib.sha256(zip_path.read_bytes()).hexdigest()
    (out_dir / "SHA256SUMS.txt").write_text(f"{sha}  {name}\n", encoding="utf-8")

    info = {
        "tag": tag,
        "revision": revision,
        "moduleId": prop["id"],
        "version": prop["version"],
        "versionCode": int(prop["versionCode"]),
        "zipName": name,
        "zipSha256": sha,
        "publication": publish,
        "prerelease": prerelease,
    }
    (out_dir / "build-info.json").write_text(json.dumps(info, indent=2) + "\n", encoding="utf-8")

    gh_repo = os.environ.get("GH_REPO", "VirgoooooX/HyperOS4-AutoVPN")
    release_base = "https://" + "github.com/" + gh_repo + f"/releases/download/{tag}"
    update_meta = {
        "version": prop["version"],
        "versionCode": int(prop["versionCode"]),
        "zipUrl": f"{release_base}/{name}",
        "changelog": f"{release_base}/RELEASE_NOTES.md",
        "sha256": sha,
        "sha256Url": f"{release_base}/SHA256SUMS.txt",
    }
    (out_dir / "update.json").write_text(json.dumps(update_meta, indent=2) + "\n", encoding="utf-8")

    status = "Publication build" if publish else "REHEARSAL ONLY - not for distribution"
    notes_file = ROOT / "docs" / "releases" / f"{version}.md"
    summary = notes_file.read_text(encoding="utf-8").strip() if notes_file.is_file() else f"# AutoVPN for HyperOS 4 {tag}"
    highlights = os.environ.get("HIGHLIGHTS", "").strip()
    notes_parts = [summary, status]
    if highlights:
        notes_parts.append(highlights)
    notes_parts.append(
        f"- Revision: `{revision}`\n"
        f"- Module ID: `{prop['id']}`\n"
        f"- Version code: `{prop['versionCode']}`\n"
        f"- ZIP SHA-256: `{sha}`\n"
    )
    (out_dir / "RELEASE_NOTES.md").write_text("\n\n".join(notes_parts), encoding="utf-8")
    print(f"Packaged {name}, SHA-256 {sha}")


if __name__ == "__main__":
    require(len(sys.argv) == 2 and sys.argv[1] in ("local", "source", "package"), "Use: local | source | package")
    {"local": cmd_local, "source": cmd_source, "package": cmd_package}[sys.argv[1]]()
