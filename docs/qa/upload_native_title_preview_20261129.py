#!/usr/bin/env python3
"""One-time upload of the reviewed Nov 29 native title preview, no checkout changes."""
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zipfile

BRANCH = "docs/native-title-preview-20261129"
REVISION = "eb57ed5f72b997d4079744611727cdc6cf4bb7de"
HASHES = {
    "01-title-night.png": "9254bec8a6aa87b76091fb9c422306ccc077fd647afe5e07ec1ce80a27106365",
    "02-title-dawn.png": "b1cf2d610237c3198f2a4d499522cb42812fb4e42aa57969930a6a1dfba7fc11",
    "03-title-day.png": "68be23da7971c6aa084356b49b67d692fde93ca6cd370e79a6007d04d50cfc9f",
    "04-title-neon-dip.png": "2875c3a2f42330a0ca54d60fc7ecd17dfe7e1f2b5424c8d753f4dee7910ecd8e",
    "capture.json": "9589010869053bb9569932a9c03f747f9d5e2e451d3566f8964fd21d437dc9ab",
}
START = "<!-- live-title-gallery:start -->"
END = "<!-- live-title-gallery:end -->"
DEST = "docs/screenshots/title/"

def require(ok, reason):
    if not ok:
        raise SystemExit(reason)

def git(*args, data=None, env=None):
    return subprocess.check_output(["git", *args], input=data, env=env)

def main():
    require(len(sys.argv) == 2, "Provide the original capture ZIP.")
    with zipfile.ZipFile(Path(sys.argv[1])) as archive:
        require(len(archive.namelist()) == len(HASHES) and set(archive.namelist()) == set(HASHES), "Unexpected ZIP inventory.")
        files = {name: archive.read(name) for name in HASHES}
    for name, raw in files.items():
        require(hashlib.sha256(raw).hexdigest() == HASHES[name], "Original bytes mismatch: " + name)
        if name.endswith(".png"):
            require(raw[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">II", raw[16:24]) == (1920, 1080), "Invalid PNG: " + name)
    manifest = json.loads(files["capture.json"])
    require(manifest["source_revision"] == REVISION and manifest["renderer"] == "forward_plus" and manifest["driver"] == "vulkan", "Capture provenance mismatch.")
    git("fetch", "origin", "refs/heads/" + BRANCH + ":refs/remotes/origin/" + BRANCH)
    base = git("rev-parse", "refs/remotes/origin/" + BRANCH).decode().strip()
    require(not git("ls-tree", "-r", "--name-only", base, "--", DEST).strip(), "Gallery already exists; no overwrite.")
    readme = git("show", base + ":README.md").decode("utf-8")
    require(readme.count(START) == readme.count(END) == 1, "Missing/duplicate gallery markers.")
    start = readme.index(START)
    end = readme.index(END) + len(END)
    require(start < end, "Invalid gallery marker order.")
    body = readme[:start].rstrip() + "\n\n" + readme[end:].lstrip()
    heading, _, rest = body.partition("\n")
    require(heading == "# NIGHTGRID: AFTERHOURS", "Unexpected README heading.")
    block = (START + "\n"
        "![NightGrid: Afterhours \u2014 live title screen in Brickwater at night](docs/screenshots/title/01-title-night.png)\n\n"
        "*Actual in-engine title screen, captured at 1920\u00d71080 on an NVIDIA RTX 3060 using Godot Forward+/Vulkan. Development revision " + chr(96) + REVISION[:12] + chr(96) + ".*\n\n"
        "[Dawn](docs/screenshots/title/02-title-dawn.png) \u00b7 [Daylight](docs/screenshots/title/03-title-day.png) \u00b7 [Neon fault](docs/screenshots/title/04-title-neon-dip.png) \u00b7 [Capture provenance](docs/screenshots/title/capture.json)\n" + END)
    note = "*Native development preview from the review branch, not the current public release. Vehicle reflection refinement and mist performance validation are still in progress.*"
    updated = heading + "\n\n" + block + "\n\n" + note + "\n\n" + rest.lstrip()
    updated = updated.replace("Native visual and performance review remains pending.", "The first native preview is shown above; revised optics and mist performance review remain pending.")
    uploads = {DEST + name: raw for name, raw in files.items()}
    uploads["README.md"] = updated.encode("utf-8")
    with tempfile.TemporaryDirectory(prefix="nightgrid-title-index-") as temp:
        env = dict(os.environ, GIT_INDEX_FILE=str(Path(temp) / "index"))
        git("read-tree", base, env=env)
        for path, raw in uploads.items():
            blob = git("hash-object", "-w", "--stdin", data=raw).decode().strip()
            git("update-index", "--add", "--cacheinfo", "100644," + blob + "," + path, env=env)
        tree = git("write-tree", env=env).decode().strip()
        commit = git("commit-tree", tree, "-p", base, "-m", "Publish verified native 1080p title preview").decode().strip()
        changed = set(git("diff-tree", "--no-commit-id", "--name-only", "-r", commit).decode().splitlines())
        require(changed == set(uploads), "Unexpected commit scope; not pushing.")
        for path, raw in uploads.items():
            require(git("show", commit + ":" + path) == raw, "Git bytes mismatch: " + path)
        git("push", "origin", commit + ":refs/heads/" + BRANCH)
    print("NATIVE TITLE PREVIEW PUSHED:", commit)
    print("Four original 1920x1080 PNGs and capture.json; README updated. Working tree and current HEAD unchanged.")

if __name__ == "__main__":
    main()
