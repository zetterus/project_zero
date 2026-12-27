#!/usr/bin/env python3
"""Export Godot 4 Web build and publish to GitHub Pages, itch.io, or both."""
import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
GAME_DIR = ROOT_DIR / "game"
EXPORT_DIR = GAME_DIR / "export" / "web"
PRESETS_FILE = GAME_DIR / "export_presets.cfg"
CONFIG_FILE = Path(__file__).resolve().parent / "publish_config.json"


def load_config() -> dict:
    if not CONFIG_FILE.exists():
        raise FileNotFoundError(f"Config not found: {CONFIG_FILE}")
    return json.loads(CONFIG_FILE.read_text(encoding="utf-8"))


def detect_web_preset_name() -> str:
    if PRESETS_FILE.exists():
        text = PRESETS_FILE.read_text(encoding="utf-8")
        match = re.search(r'^\s*name="([^"]+)"', text, re.MULTILINE)
        if match:
            return match.group(1)
    return "Web"


def run_cmd(cmd: list[str], cwd: Path | None = None, dry_run: bool = False) -> None:
    print(f"> {' '.join(cmd)}")
    if dry_run:
        return
    subprocess.run(cmd, cwd=str(cwd) if cwd else None, check=True)


def export_web(godot_exe: str, preset: str, dry_run: bool) -> None:
    if not dry_run and not Path(godot_exe).exists():
        raise FileNotFoundError(f"Godot console executable not found: {godot_exe}")
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    index_path = EXPORT_DIR / "index.html"
    run_cmd(
        [
            godot_exe,
            "--headless",
            "--path",
            str(GAME_DIR),
            "--export-release",
            preset,
            str(index_path),
        ],
        dry_run=dry_run,
    )


def publish_github_pages(cfg: dict, dry_run: bool) -> None:
    gh_cfg = cfg["github_pages"]
    remote = gh_cfg.get("remote", "origin")
    branch = gh_cfg.get("branch", "gh-pages")

    if not dry_run:
        if not (ROOT_DIR / ".git").exists():
            raise RuntimeError("Git repository is not initialized in project root.")
        if not (EXPORT_DIR / "index.html").exists():
            raise FileNotFoundError(f"Missing Web export at {EXPORT_DIR / 'index.html'}")

    with tempfile.TemporaryDirectory() as tmp_dir:
        tmp_path = Path(tmp_dir)
        run_cmd(["git", "init"], cwd=tmp_path, dry_run=dry_run)
        if not dry_run:
            shutil.copytree(EXPORT_DIR, tmp_path, dirs_exist_ok=True)
            (tmp_path / ".nojekyll").write_text("", encoding="utf-8")
            remote_url = subprocess.check_output(
                ["git", "remote", "get-url", remote], cwd=str(ROOT_DIR), text=True
            ).strip()
        else:
            remote_url = f"<{remote}>"

        run_cmd(["git", "checkout", "-B", branch], cwd=tmp_path, dry_run=dry_run)
        run_cmd(["git", "add", "."], cwd=tmp_path, dry_run=dry_run)
        run_cmd(["git", "commit", "-m", "Deploy Web build to GitHub Pages"], cwd=tmp_path, dry_run=dry_run)
        run_cmd(["git", "remote", "add", remote, remote_url], cwd=tmp_path, dry_run=dry_run)
        run_cmd(["git", "push", "--force", remote, branch], cwd=tmp_path, dry_run=dry_run)


def publish_itch(cfg: dict, dry_run: bool) -> None:
    itch_cfg = cfg["itch_io"]
    butler = itch_cfg.get("butler_exe", "butler")
    target = itch_cfg.get("target", "")
    if not target or target.startswith("USERNAME/"):
        raise ValueError("Set your actual itch.io target (user/game:html5) in tools/publish_config.json")
    run_cmd([butler, "push", str(EXPORT_DIR), target], dry_run=dry_run)


def main() -> int:
    cfg = load_config()
    parser = argparse.ArgumentParser(description="Export and publish Project SECTOR ZERO Web build.")
    parser.add_argument(
        "--target",
        choices=["github", "itch", "both"],
        default=cfg.get("default_target", "github"),
        help="Publish destination (default from publish_config.json).",
    )
    parser.add_argument("--preset", default=detect_web_preset_name(), help="Godot export preset name.")
    parser.add_argument("--skip-export", action="store_true", help="Skip Godot export and publish existing build.")
    parser.add_argument("--dry-run", action="store_true", help="Print commands without executing.")
    args = parser.parse_args()

    if not args.skip_export:
        export_web(cfg["godot_console_exe"], args.preset, args.dry_run)

    if args.target in ("github", "both"):
        publish_github_pages(cfg, args.dry_run)
    if args.target in ("itch", "both"):
        publish_itch(cfg, args.dry_run)

    print("Done.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
