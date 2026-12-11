"""Run the real 4.8 Forward+ multi-bounce AO A/B diagnostic in isolated processes."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import uuid

ROOT = Path(__file__).resolve().parent.parent
SETTING = "lights_and_shadows/multi_bounce_occlusion/enabled"
SCRIPT = "res://tools/qa/capture_multibounce_ao.gd"
MODES = ("off", "on")
VARY = {"mode", "startup_setting", "sha256"}


def run_capture(godot: str, site: str, mode: str, directory: Path, fixture: bool,
                source: Path, campus: Path | None) -> dict:
    directory.mkdir()
    user_dir_name = "afterhours-ao-" + uuid.uuid4().hex
    override = source / "override.cfg"
    config = ("[application]\nconfig/use_custom_user_dir=true\n"
              f'config/custom_user_dir_name="{user_dir_name}"\n'
              f"[rendering]\n{SETTING}={str(mode == 'on').lower()}\n")
    args = [godot, "--path", str(source), "--audio-driver", "Dummy", "--script", SCRIPT]
    env = dict(os.environ, NIGHTGRID_AO_SITE=site, NIGHTGRID_AO_MODE=mode, NIGHTGRID_AO_OUT=str(directory))
    for var in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        profile = directory / ("profile-" + var.lower())
        profile.mkdir()
        env[var] = str(profile)
    if fixture:
        args += ["--headless"]
    else:
        args += ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan",
                 "--resolution", "1920x1080"]
    args += ["--"]
    if fixture:
        args += ["--fixture-check"]
    if site == "hq":
        env["NIGHTGRID_CAMPUS_REVIEW_DIR"] = str(campus)
        args += ["--synaxis-campus-preview", "--synaxis-staff-core"]
    # The engine reads the override during initialization. Never rewrite tracked
    # project.godot, and never replace someone else's local override.
    with override.open("x", encoding="utf-8") as handle:
        handle.write(config)
    try:
        with (directory / "run.log").open("w", encoding="utf-8") as log:
            subprocess.run(args, stdout=log, stderr=subprocess.STDOUT, env=env, check=True, timeout=195)
    finally:
        if override.exists() and not override.is_symlink() and override.read_text(encoding="utf-8") == config:
            override.unlink()
    log_text = (directory / "run.log").read_text(encoding="utf-8", errors="replace")
    if "AO_REVIEW PASS:" not in log_text or any(x in log_text for x in ("SCRIPT ERROR:", "Parse Error:", "ERROR:")):
        raise ValueError(f"Review diagnostic failed; see {directory / 'run.log'}")
    record = json.loads((directory / "capture.json").read_text(encoding="utf-8"))
    if not fixture and hashlib.sha256((directory / "frame.png").read_bytes()).hexdigest() != record["sha256"]:
        raise ValueError(f"Framebuffer checksum mismatch: {directory}")
    return record


def compare(before: dict, after: dict, fixture: bool) -> bool | None:
    if before["mode"] != "off" or before["startup_setting"] is not False or after["mode"] != "on" or after["startup_setting"] is not True:
        raise ValueError("Capture startup modes were not observed as off/on")
    for key in set(before) | set(after):
        if key not in VARY and before.get(key) != after.get(key):
            raise ValueError(f"A/B inputs do not match: {key}")
    if before["headless_fixture_only"] is not fixture:
        raise ValueError("Wrong evidence mode")
    if before["auto_exposure"] or not before["ssao"]:
        raise ValueError("Comparison requires locked exposure and working SSAO")
    return None if fixture else before["sha256"] != after["sha256"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path, help="Godot 4.8 executable (Windows console binary recommended)")
    parser.add_argument("--out", required=True, type=Path, help="New output folder, outside the checkout")
    parser.add_argument("--site", choices=("brickwater", "hq", "both"), default="both")
    parser.add_argument("--campus", type=Path, help="Validated retained-campus GLB/manifest directory for the HQ preview")
    parser.add_argument("--fixture-check", action="store_true", help="Headless test of the real scene setup; does not render images")
    options = parser.parse_args()
    out = options.out.resolve()
    if out.is_relative_to(ROOT):
        parser.error("--out must be outside the checkout")
    if (ROOT / "override.cfg").exists() or (ROOT / "override.cfg").is_symlink():
        parser.error("Use an isolated worktree without an existing override.cfg")
    godot = str(options.godot.resolve(strict=True))
    version = subprocess.check_output([godot, "--version"], text=True, timeout=15).strip()
    if not version.startswith("4.8.stable.official."):
        parser.error(f"Require the official Godot 4.8 stable build, got {version}")
    sites = ("brickwater", "hq") if options.site == "both" else (options.site,)
    campus = options.campus.resolve(strict=True) if options.campus else None
    if "hq" in sites and (campus is None or not (campus / "campus_layout.json").is_file()
                          or not (campus / "ground_envelope_campus_candidate.glb").is_file()):
        parser.error("HQ requires --campus pointing to the existing retained-campus candidate")
    out.mkdir(parents=True)
    revision = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    summary = {"revision": revision, "headless_fixture_only": options.fixture_check, "sites": {}}
    for site in sites:
        path = out / site
        path.mkdir()
        records = {m: run_capture(godot, site, m, path / m, options.fixture_check, ROOT, campus) for m in MODES}
        summary["sites"][site] = {"different_framebuffer": compare(records["off"], records["on"], options.fixture_check), **records}
    (out / "comparison.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote matched AO comparison metadata to {out / 'comparison.json'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
