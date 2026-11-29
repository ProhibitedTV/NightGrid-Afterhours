"""Copy selected already baked candidates into a game checkout for development integration.
No regeneration, no network, no Git writes, no final visual approval.
"""
import argparse
import json
from pathlib import Path
import shutil
import tempfile
from refine import load, sha, source, verified, settings_signature

ROOT = Path(__file__).resolve().parents[2]
SLOTS = {
    "carton-a": ("night3-coastal-001", "night3-coastal.crushed-carton.v1", "lod1.glb"),
    "carton-b": ("night3-coastal-001", "night3-coastal.crushed-carton.v2", "lod1.glb"),
    "bottle": ("night3-coastal-001", "night3-coastal.discarded-bottle.v1", "lod2.glb"),
    "pipe": ("night3-coastal-001", "night3-coastal.copper-pipe.v1", "lod1.glb"),
    "clock": ("night2-brickwater-reuse-001", "night2-brickwater.workshop-punch-clock.v1", "lod1.glb"),
    "drawer": ("night2-brickwater-reuse-001", "night2-brickwater.workshop-parts-drawer.v1", "lod1.glb"),
    "drill": ("night2-brickwater-reuse-001", "night2-brickwater.drill-press.v1", "lod1.glb"),
    "tie-plate": ("night2-brickwater-reuse-001", "night2-brickwater.brick-wall-tie-plate.v1", "lod2.glb"),
    "hose-station": ("night2-brickwater-reuse-001", "night2-brickwater.hose-coupling-station.v1", "lod1.glb"),
}

def require(ok, reason):
    if not ok:
        raise ValueError(reason)

def resolve_candidate(library, batch, key, lod):
    raw = library / ("visual-" + batch) / "candidates" / key
    refined = library / ("refined-" + batch)
    report = load(refined / "godot-1024.json")
    require(report["schema"] == 1 and report["scope"] == "headless structural import only"
            and report["engine"]["version"].startswith("4.7.2"), "Invalid Godot report")
    review = load(refined / "review-1024.json")
    matches = [x for x in review["rows"] if x["candidate"] == key and x["status"] == "review-required"]
    require(len(matches) == 1, "Missing review record: " + key)
    versions = matches[0]["versions"]
    require(len(versions) == 1, "Ambiguous refinement version: " + key)
    item = versions[0]
    sig = item["signature"]
    require(len(sig) == 64 and all(c in "0123456789abcdef" for c in sig), "Invalid signature")
    folder = refined / key / sig
    require(folder.resolve() == folder and not folder.is_symlink(), "Symlinked source")
    manifest = folder / "refinement.json"
    info = load(manifest)
    require(sha(manifest) == item["manifest_sha256"] and info["candidate"] == key
            and info["settings"]["source"] == source(raw)
            and info["settings"]["bake_size"] == 1024
            and settings_signature(info["settings"]) == sig and verified(folder, sig),
            "Invalid or stale candidate: " + key)
    results = [x for x in report["rows"] if x["candidate"] == key and x["signature"] == sig]
    require(len(results) == 1, "Missing matching Godot result: " + key)
    result = results[0]
    digest = info["outputs"][lod]["sha256"]
    require(result["status"] == "import-passed" and result["manifest_sha256"] == sha(manifest)
            and result["files"][lod]["sha256"] == digest, "Import evidence mismatch: " + key)
    src = folder / lod
    require(not src.is_symlink() and src.stat().st_size <= 20 * 1024**2, "Invalid payload size")
    return src, {"candidate": key, "batch": batch, "signature": sig, "lod": lod,
                 "sha256": digest, "triangles": info["outputs"][lod]["triangles"],
                 "manifest_sha256": sha(manifest), "godot_report_sha256": sha(refined / "godot-1024.json")}

def stage(library, dest):
    inputs = {slot: resolve_candidate(library, *spec) for slot, spec in SLOTS.items()}
    total = sum(src.stat().st_size for src, _ in inputs.values())
    require(total <= 60 * 1024**2, "Candidate payload exceeds 60 MiB")
    data = {"schema": 1, "status": "private-candidate-not-approved",
            "entries": {slot: record for slot, (_, record) in inputs.items()}}
    if dest.exists():
        require(not dest.is_symlink() and load(dest / "manifest.json") == data
                and set(p.name for p in dest.iterdir()) == {"manifest.json", *(s + ".bin" for s in inputs)}
                and all(not (dest / (s + ".bin")).is_symlink()
                        and sha(dest / (s + ".bin")) == rec["sha256"] for s, (_, rec) in inputs.items()),
                "Existing staged props differ; preserve them, never overwrite")
    else:
        require(shutil.disk_usage(dest.parent).free >= total + 25 * 1024**3, "SSD reserve")
        with tempfile.TemporaryDirectory(prefix=".creator-props-", dir=dest.parent) as tmp:
            root = Path(tmp) / "payload"
            root.mkdir()
            for slot, (src, rec) in inputs.items():
                target = root / (slot + ".bin")
                shutil.copyfile(src, target)
                require(sha(target) == rec["sha256"] and sha(src) == rec["sha256"], "Copy mismatch")
            (root / "manifest.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
            require(not dest.exists(), "Concurrent staging")
            root.rename(dest)
    print("CREATOR_PROPS STAGED:", len(inputs), "existing baked GLBs,", total, "bytes")
    for slot, (_, rec) in inputs.items():
        print(slot, rec["candidate"], rec["lod"], rec["triangles"], rec["sha256"])

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--library", type=Path, required=True)
    p.add_argument("--execute", action="store_true", required=True)
    a = p.parse_args()
    stage(a.library.resolve(strict=True), ROOT / "assets/creator_playtest_props")
