"""Produce a bounded, offline review packet for the current checkout."""
import argparse
import difflib
import hashlib
import json
import subprocess
from pathlib import Path

from catalog import HERE, ROOT, STAGES, read, require
from geometry import report


def transitions(previous, current):
    prior = {a["id"]: a for a in previous["assets"]}
    for entry in current["assets"]:
        old = prior.get(entry["id"])
        if not old:
            require(entry["status"] == "candidate", "New registration must start at candidate stage")
            continue
        require(STAGES.index(entry["status"]) <= STAGES.index(old["status"]) + 1,
                "Cannot skip a review stage")
        require(entry["build"] >= old["build"] + (entry["files"] != old["files"]),
                "Changed files need a new build")


def packet(output):
    path = HERE / "catalog.json"
    doc = read(path)
    rows = report(doc)
    # On a PR merge ref the first parent is the target branch.
    before = subprocess.check_output(["git", "show", "HEAD^1:tools/asset_forge/catalog.json"],
                                     cwd=ROOT).decode("utf-8")
    transitions(json.loads(before), doc)
    diff = difflib.unified_diff(before.splitlines(True), path.read_text(encoding="utf-8").splitlines(True),
                                fromfile="parent/catalog.json", tofile="current/catalog.json")
    receipt = read(ROOT / "docs/asset_forge/service-bracket-receipt.json")
    script = (HERE / "bracket_blender.py").read_bytes().replace(b"\r\n", b"\n")
    require(receipt["author_sha256"] == hashlib.sha256(script).hexdigest()
            and receipt["recipe"] == read(HERE / "service-bracket.json")
            and receipt["status"] == "candidate", "Stale candidate receipt")
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    base = f"https://github.com/ProhibitedTV/NightGrid-Afterhours/blob/{revision}/docs/asset_forge/"
    shots = []
    for phase in ("before", "after"):
        name = f"native/night-{phase}.jpg"
        data = (ROOT / "docs/asset_forge" / name).read_bytes()
        require(len(data) <= 1024**2 and data.startswith(b"\xff\xd8"), "Invalid night capture")
        shots.append(f"- [{phase}]({base}{name}) SHA-256 {hashlib.sha256(data).hexdigest()}\n")
    files = {"manifest.diff": "".join(diff) or "No catalog changes\n",
             "models-sources-hashes.json": json.dumps(rows, indent=2, sort_keys=True)+"\n",
             "workstation-candidate.json": json.dumps(receipt, indent=2, sort_keys=True)+"\n",
             "review.md": "# Asset Forge review\n\n"
             "The workstation receipt records an offline candidate. The optional rebuild job "
             "publishes its own Blender preview. This check does not run Blender.\n\n"
             "## Native Godot captures\n\nHistorical Brickwater builds 1 and 2. "
             f"[Read the conditions]({base}VALIDATION.md). Preflight cannot approve art.\n\n"
             + "".join(shots)}
    require(sum(len(v.encode()) for v in files.values()) <= 1024**2, "Review exceeds one MiB")
    output.mkdir(parents=True, exist_ok=False)
    for filename, content in files.items():
        (output / filename).write_text(content, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    packet(parser.parse_args().directory)
