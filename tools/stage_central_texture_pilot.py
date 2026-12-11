#!/usr/bin/env python3
"""Create a disposable A/B worktree; never change the normal project's imports."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ("diffuse_2k.jpg", "nor_gl_2k.png", "rough_2k.png")
ORIGINAL = "assets/pbr/polyhaven/brick_wall_001_"
PILOT = "assets/pbr/texture_pilot/brick_wall_001_"
SCRIPT = Path("scripts/central_exchange_frontages.gd")


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def stage(out: Path, mode: str) -> None:
    out = out.resolve()
    if out.exists() or ROOT in out.parents or out in ROOT.parents:
        raise ValueError("Choose a new directory outside the source checkout")
    revision = git("rev-parse", "HEAD")
    if git("status", "--porcelain", "--untracked-files=no"):
        raise ValueError("Commit the trial tooling first; A/B must start from identical source")
    subprocess.run(["git", "-C", str(ROOT), "worktree", "add", "--detach", str(out), revision],
                   check=True)
    streamed = mode == "streamed"
    script = out / SCRIPT
    before = script.read_text(encoding="utf-8")
    marker = 'const PBR_ROOT = "res:" + "//' + ORIGINAL + '"'
    if before.count(marker) != 1:
        raise ValueError("Central Exchange facade source changed")
    script.write_text(before.replace(marker, marker.replace(ORIGINAL, PILOT)), encoding="utf-8")
    settings = out / "override.cfg"
    settings.write_text(
        "[rendering]\ntextures/vram_compression/import_s3tc_bptc=true\n"
        f"textures/streaming/enabled={str(streamed).lower()}\n", encoding="utf-8")
    hashes = {}
    for suffix in SOURCES:
        source = out / (ORIGINAL + suffix)
        target = out / (PILOT + suffix)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        relative = target.relative_to(out).as_posix()
        hashes[relative] = hashlib.sha256(target.read_bytes()).hexdigest()
        importer = "streamed_texture_2d" if streamed else "texture"
        texture = "StreamedTexture2D" if streamed else "CompressedTexture2D"
        normal = 1 if suffix == "nor_gl_2k.png" else 2
        target.with_suffix(target.suffix + ".import").write_text(
            f'[remap]\nimporter="{importer}"\ntype="{texture}"\n\n'
            f'[deps]\nsource_file="res://{relative}"\n\n'
            f'[params]\ncompress/normal_map={normal}\ncompress/high_quality=false\n'
            'compress/mode=2\nmipmaps/generate=true\ndetect_3d/compress_to=0\n',
            encoding="utf-8")
    (out / "texture-pilot.json").write_text(json.dumps({
        "source_revision": revision, "mode": mode, "texture_sha256": hashes,
    }, indent=2) + "\n", encoding="utf-8")
    print(f"Staged {mode} Central Exchange texture trial: {out}")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--mode", required=True, choices=["baseline", "streamed"])
    a = p.parse_args()
    stage(a.out, a.mode)


if __name__ == "__main__":
    main()
