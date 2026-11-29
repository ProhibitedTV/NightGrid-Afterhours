"""Mirror existing Anubis runtime derivatives into a Git-trackable library.

No generation, no network, no Git writes. Technical validity is not final art
approval. Output one new immutable batch directory per invocation; keep raw
concepts, caches, and rejected versions on the NAS.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import tempfile

KEY = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9_.-]*")
HEX = re.compile(r"[0-9a-f]{64}")
MESHES = ("lod0.glb", "lod1.glb", "lod2.glb", "collision.glb")
MAPS = ("basecolor.png", "normal.png", "orm.png")
MAX_FILE = 90 * 1024**2
MAX_BATCH = 1500 * 1024**2

def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def load(path):
    return json.loads(path.read_text(encoding="utf-8"))

def key(value):
    if not isinstance(value, str) or not KEY.fullmatch(value) or ".." in value:
        raise ValueError("Invalid batch or candidate identifier")
    return value

def checked(path, digest, root):
    if (not path.is_file() or path.resolve() != path or not path.is_relative_to(root)
            or not isinstance(digest, str) or not HEX.fullmatch(digest)
            or not 0 < path.stat().st_size <= MAX_FILE or sha(path) != digest):
        raise ValueError("Invalid path, size or checksum: " + str(path))
    return path

def inventory(root, batch):
    batch = key(batch)
    files, entries, skipped = {}, {}, []
    def accept(prefix, record, manifest, digest, names, report, import_row=None):
        candidate = key(record["candidate"])
        signature = record["signature"]
        if not HEX.fullmatch(signature):
            raise ValueError("Invalid refinement signature")
        checked(manifest, digest, root)
        info = load(manifest)
        if info["candidate"] != candidate or info["signature"] != signature or info["status"] != "unapproved":
            raise ValueError("Manifest identity/status mismatch")
        rel = f"{prefix}/{candidate}/{signature}"
        pending = {rel+"/"+manifest.name: (manifest,digest)}
        for name in names:
            h = info["outputs"][name]["sha256"]
            if import_row is not None:
                if import_row["files"][name]["sha256"] != h:
                    raise ValueError("Import evidence hash mismatch")
                if not all(import_row["files"][name][n] > 0 for n in ("vertices","meshes","surfaces")):
                    raise ValueError("Empty imported geometry")
            pending[rel+"/"+name] = (checked(manifest.parent/name,h,root),h)
        evidence_digest = sha(report)
        evidence_path = "evidence/"+evidence_digest+".json"
        pending[evidence_path] = (checked(report,evidence_digest,root),evidence_digest)
        for name, pair in pending.items():
            if name in files and files[name][1] != pair[1]:
                raise ValueError("Conflicting candidate data")
        files.update(pending)
        entries[rel] = {"candidate":candidate,"signature":signature,"kind":prefix,
                        "path":rel,"report":evidence_path,"status":"technical-pass-art-review-pending"}

    refined = root/("refined-"+batch)
    for report in sorted(refined.glob("godot-1024.json")):
        data = load(report)
        if (data["schema"] != 1 or data["scope"] != "headless structural import only"
                or not data["engine"]["version"].startswith("4.7.2")):
            raise ValueError("Expected Godot 4.7.2 structural report")
        for row in data["rows"]:
            try:
                if row["status"] != "import-passed":
                    raise ValueError("Import did not pass")
                candidate, signature = key(row["candidate"]), row["signature"]
                if not HEX.fullmatch(signature):
                    raise ValueError("Invalid signature")
                manifest = refined/candidate/signature/"refinement.json"
                accept("meshes",row,manifest,row["manifest_sha256"],MESHES,report,row)
            except (ValueError, KeyError, TypeError, OSError) as exc:
                skipped.append({"candidate":row.get("candidate"),"kind":"meshes","reason":str(exc)})
    materials = root/"Materials"/("material-"+batch)
    for report in sorted(materials.glob("review-1024.json")):
        data = load(report)
        if data["size"] != 1024:
            raise ValueError("Expected 1024 material report")
        for row in data["rows"]:
            try:
                if row["status"] != "review-required":
                    raise ValueError("Material bake not complete")
                candidate, signature = key(row["candidate"]), row["signature"]
                if not HEX.fullmatch(signature):
                    raise ValueError("Invalid signature")
                manifest = materials/candidate/signature/"material.json"
                accept("materials",row,manifest,row["manifest_sha256"],MAPS,report)
            except (ValueError, KeyError, TypeError, OSError) as exc:
                skipped.append({"candidate":row.get("candidate"),"kind":"materials","reason":str(exc)})
    return entries, files, skipped

def export(root, batch, out, execute=False):
    root = root.resolve(strict=True)
    out = out.resolve()
    if out.exists() or out.is_relative_to(root) or root.is_relative_to(out):
        raise ValueError("Use a fresh destination outside the source library")
    entries, files, skipped = inventory(root,batch)
    if not entries:
        raise ValueError("No valid candidates in batch "+batch)
    total = sum(p.stat().st_size for p,_ in files.values())
    count = len({(e["kind"],e["candidate"]) for e in entries.values()})
    manifest = {"schema":1,"batch":batch,"status":"technical-intake-not-final-art-approval",
                "candidate_count":count,"versions":list(entries.values()),"skipped":skipped,
                "bytes":total,"files":[{"path":n,"sha256":d,"bytes":p.stat().st_size}
                    for n,(p,d) in sorted(files.items())]}
    print(json.dumps({k:manifest[k] for k in ("batch","candidate_count","bytes","skipped")},indent=2))
    if total > MAX_BATCH:
        raise ValueError("Batch exceeds 1500 MiB; split before Git transfer")
    if not execute:
        print("Preview only")
        return manifest
    out.parent.mkdir(parents=True,exist_ok=True)
    if shutil.disk_usage(out.parent).free < total*2 + 5*1024**3:
        raise ValueError("Insufficient output/Git storage reserve")
    with tempfile.TemporaryDirectory(prefix=".anubis-intake-",dir=out.parent) as tmp:
        stage = Path(tmp)/"payload"
        stage.mkdir()
        for name,(src,digest) in files.items():
            target = stage/name
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(src,target)
            if sha(target) != digest or sha(src) != digest:
                raise ValueError("Copy changed: "+name)
        (stage/"inventory.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
        if out.exists():
            raise ValueError("Destination appeared during export")
        stage.rename(out)
    return manifest

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--library",type=Path,required=True)
    p.add_argument("--batch")
    p.add_argument("--out",type=Path)
    p.add_argument("--execute",action="store_true")
    p.add_argument("--list",action="store_true")
    a = p.parse_args()
    root = a.library.resolve(strict=True)
    if a.list:
        if a.execute or a.batch or a.out:
            p.error("--list is read-only")
        batches = {p.parent.name.removeprefix("refined-") for p in root.glob("refined-*/godot-1024.json")}
        batches |= {p.parent.name.removeprefix("material-") for p in root.glob("Materials/material-*/review-1024.json")}
        for batch in sorted(batches):
            print(key(batch))
        return
    if not a.batch or a.out is None:
        p.error("--batch and --out required")
    export(root,a.batch,a.out,a.execute)

if __name__ == "__main__":
    main()
