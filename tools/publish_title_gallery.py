#!/usr/bin/env python3
"""Stage a reviewed native title gallery and promote its real frame to the README."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

from check_title_gallery import EXPECTED, require, verify

START = "<!-- live-title-gallery:start -->"
END = "<!-- live-title-gallery:end -->"
GALLERY = Path("docs/screenshots/title")
GAME_PATHS = ("project.godot", "scripts", "scenes", "assets", "shaders")
# The documented capture preparation generates these offline WAVs and Godot
# import sidecars. Only untracked files with these exact names are exempt.
RADIO_NAMES = ("report", "assigned", "ack", "contact", "search", "closed",
               "released", "unavailable", "available", "civicmotorist",
               "civictraffic", "civicpublic")
GENERATED_RADIO = {
    f"assets/audio/mbpd/{name}.wav{suffix}"
    for name in RADIO_NAMES for suffix in ("", ".import")
}


def readme_with_hero(text, revision):
    require(text.count(START) == 1 and text.count(END) == 1, "Expected one README hero block")
    start, end = text.index(START), text.index(END) + len(END)
    require(start < text.index(END), "README hero markers out of order")
    body = text[:start].rstrip() + "\n\n" + text[end:].lstrip()
    heading, sep, rest = body.partition("\n")
    require(sep and heading == "# NIGHTGRID: AFTERHOURS", "Unexpected README heading")
    block = f"""<!-- live-title-gallery:start -->
![NightGrid: Afterhours — live title screen in Brickwater at night](docs/screenshots/title/01-title-night.png)

*Actual in-engine title screen, captured at 1920×1080 on an NVIDIA RTX 3060 using Godot Forward+/Vulkan. Development revision `{revision[:12]}`.*

[Dawn](docs/screenshots/title/02-title-dawn.png) · [Daylight](docs/screenshots/title/03-title-day.png) · [Neon fault](docs/screenshots/title/04-title-neon-dip.png) · [Capture provenance](docs/screenshots/title/capture.json)
<!-- live-title-gallery:end -->"""
    return heading + "\n\n" + block + "\n\n" + rest.lstrip()


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()


def require_clean_game(repo):
    require(not git(repo, "status", "--porcelain", "--untracked-files=no", "--", *GAME_PATHS),
            "Game source contains uncommitted tracked changes")
    # NUL-delimited names avoid Git quoting and ambiguous whitespace.
    raw = subprocess.check_output(["git", "-C", str(repo), "ls-files",
                                   "--others", "--exclude-standard", "-z", "--", *GAME_PATHS])
    untracked = {name.decode("utf-8", errors="surrogateescape")
                 for name in raw.split(b"\0") if name}
    require(not untracked - GENERATED_RADIO, "Game source contains unexpected untracked changes")


def publish(repo, folder, revision):
    repo = repo.resolve(strict=True)
    folder = folder.resolve(strict=True)
    result = verify(folder, revision, native=True)
    require(git(repo, "cat-file", "-t", revision) == "commit", "Capture source is not a Git commit")
    require(not git(repo, "diff", "--name-only", revision, "HEAD", "--",
                    "project.godot", "scripts", "scenes", "assets", "shaders"),
            "Game source changed since capture; recapture on this checkout")
    require(not git(repo, "status", "--porcelain", "--", "README.md", str(GALLERY)),
            "README or title gallery contains uncommitted changes")
    require_clean_game(repo)
    readme = repo / "README.md"
    destination = repo / GALLERY
    require(destination.resolve().is_relative_to(repo) and not destination.is_symlink(),
            "Gallery destination escapes checkout")
    require(folder != destination.resolve(), "Capture folder must be separate from published gallery")
    updated = readme_with_hero(readme.read_text(encoding="utf-8"), revision)
    names = [*EXPECTED, "capture.json"]
    require(not any((destination / name).is_symlink() for name in names),
            "Gallery destination contains symlinks")
    destination.mkdir(parents=True, exist_ok=True)
    for name in names:
        shutil.copyfile(folder / name, destination / name)
    verify(destination, revision, native=True)
    readme.write_text(updated, encoding="utf-8")
    return result


def check_published(repo, require_native=False):
    """Allow a pending placeholder only until native art has been published."""
    readme = (repo / "README.md").read_text(encoding="utf-8")
    destination = repo / GALLERY
    manifest = destination / "capture.json"
    if not manifest.exists():
        require(not require_native, "Previously published native gallery is missing")
        require(not destination.exists() and "docs/screenshots/title/" not in readme,
                "Incomplete native title gallery")
        require(readme.count(START) == 1 and readme.count(END) == 1,
                "Missing or duplicate README title hero markers")
        return "Native title hero pending"
    revision = json.loads(manifest.read_text(encoding="utf-8"))["source_revision"]
    verify(destination, revision, native=True)
    require(readme == readme_with_hero(readme, revision),
            "README must retain the verified native hero immediately under its heading")
    return "Published native title gallery verified"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?")
    parser.add_argument("--revision")
    parser.add_argument("--check-published", action="store_true")
    parser.add_argument("--require-native", action="store_true")
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--visual-reviewed", action="store_true",
                        help="Confirm all four native frames were personally inspected")
    args = parser.parse_args()
    try:
        if args.check_published:
            print(check_published(args.repo, args.require_native))
            return 0
        require(args.folder is not None and args.revision, "Provide capture folder and revision")
        require(args.visual_reviewed, "Inspect the actual frames before publication")
        result = publish(args.repo, args.folder, args.revision)
        print("Native title gallery prepared:", result["revision"], result["resolution"])
        print("Review git diff; commit README.md and docs/screenshots/title together.")
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as exc:
        print("TITLE PUBLICATION FAILED:", exc, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
