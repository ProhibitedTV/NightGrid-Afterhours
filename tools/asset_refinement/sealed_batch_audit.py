"""Audit an existing raw visual batch against its sealed catalog, without writing."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import os

KEY=re.compile(r"[a-z0-9][a-z0-9.-]{0,100}")
BATCH=re.compile(r"visual-[a-z0-9][a-z0-9-]{0,40}")
HEX=re.compile(r"[a-f0-9]{64}")

def unique_pairs(pairs):
    result={}
    for key,value in pairs:
        if key in result:
            raise ValueError("Duplicate JSON key: "+key)
        result[key]=value
    return result

def read_json(path,limit=16*1024**2):
    if path.is_symlink() or not path.is_file():
        raise ValueError("Missing or unsafe metadata: "+str(path))
    with path.open("rb") as f:
        data=f.read(limit+1)
    if len(data)>limit:
        raise ValueError("Oversized metadata: "+str(path))
    return json.loads(data,object_pairs_hook=unique_pairs)

def sha(path):
    with path.open("rb") as f:
        h=hashlib.sha256()
        for block in iter(lambda:f.read(1024*1024),b""):
            h.update(block)
    return h.hexdigest()

def sealed_jobs(root):
    lock=read_json(root/"catalog.lock.json")
    catalog=lock["catalog"]
    canonical=json.dumps(catalog,sort_keys=True,separators=(",",":"))
    identity=hashlib.sha256(canonical.encode()).hexdigest()
    if (lock["sha256"]!=identity or catalog["schema"]!=1
            or lock["batch"]!=catalog["batch"] or root.name!=lock["batch"]
            or not BATCH.fullmatch(root.name)):
        raise ValueError("Sealed catalog identity mismatch")
    variants,assets=catalog["variants"],catalog["assets"]
    if (type(variants) is not int or not 1<=variants<=16 or not isinstance(assets,list)
            or not 1<=len(assets)<=10000 or len(assets)*variants>20000):
        raise ValueError("Invalid sealed catalog dimensions")
    jobs=[]
    seen=set()
    for asset in assets:
        key=asset["id"]
        if (not isinstance(key,str) or not KEY.fullmatch(key) or ".." in key or key in seen
                or asset["kind"] not in ("prop","material")):
            raise ValueError("Invalid or duplicate sealed asset")
        seen.add(key)
        for variant in range(variants):
            seed=int(hashlib.sha256(f"{key}:{variant}".encode()).hexdigest()[:8],16)
            jobs.append(dict(asset,variant=variant,seed=seed,key=f"{key}.v{variant+1}"))
    return identity,jobs

def inspect(folder,job,stage,input_sha=None):
    name="concept.png" if stage=="image" else "mesh.glb"
    data,meta=folder/name,folder/(stage+".json")
    if any(p.is_symlink() for p in (folder,data,meta)):
        return "invalid",None
    if not data.exists() and not meta.exists():
        return "missing",None
    if not data.is_file() or not meta.is_file():
        return "incomplete",None
    try:
        # Detect ordinary concurrent replacements during a read; this does not
        # establish a locked snapshot of an actively written batch.
        before=[(p.stat().st_size,p.stat().st_mtime_ns,p.stat().st_ino) for p in (data,meta)]
        info=read_json(meta)
        actual=sha(data)
        after=[(p.stat().st_size,p.stat().st_mtime_ns,p.stat().st_ino) for p in (data,meta)]
        if before!=after:
            return "changed-during-read",None
        if (before[0][0]==0 or info["job"]!=job or info["sha256"]!=actual
                or (stage=="mesh" and info.get("input_sha256")!=input_sha)):
            return "invalid",None
        return "verified",actual
    except (OSError,ValueError,TypeError,KeyError):
        return "invalid",None

def audit(root,expected_lock=None):
    if root.is_symlink() or not root.is_dir():
        raise ValueError("Missing or unsafe batch root")
    # Check both the supplied and canonical path, so an alias to an
    # unmounted NAS cannot silently audit a local fallback directory.
    supplied=root.absolute()
    root=root.resolve(strict=True)
    mount=Path("/mnt/z")
    if any(mount==p or mount in p.parents for p in (supplied,root)) and not os.path.ismount(mount):
        raise ValueError("NAS not mounted")
    if supplied!=root:
        raise ValueError("Use a canonical batch path without symlink or traversal components")
    lockpath=root/"catalog.lock.json"
    if lockpath.is_symlink() or not lockpath.is_file():
        raise ValueError("Missing or unsafe sealed catalog")
    if lockpath.stat().st_size>16*1024**2:
        raise ValueError("Oversized sealed catalog")
    lock_sha=sha(lockpath)
    if expected_lock is not None and (not HEX.fullmatch(expected_lock) or lock_sha!=expected_lock):
        raise ValueError("Recorded catalog lock file hash mismatch")
    identity,jobs=sealed_jobs(root)
    bank=root/"candidates"
    if bank.is_symlink() or (bank.exists() and not bank.is_dir()):
        raise ValueError("Unsafe candidate bank")
    rows=[]
    for job in jobs:
        folder=bank/job["key"]
        image,image_sha=inspect(folder,job,"image")
        mesh="not-required"
        if job["kind"]=="prop":
            mesh,_=inspect(folder,job,"mesh",image_sha) if image=="verified" else ("blocked-by-image",None)
        rows.append({"key":job["key"],"kind":job["kind"],"image":image,"mesh":mesh})
    if (lockpath.is_symlink() or not lockpath.is_file() or lockpath.stat().st_size>16*1024**2
            or sha(lockpath)!=lock_sha):
        raise ValueError("Catalog lock changed during audit")
    expected_keys={j["key"] for j in jobs}
    extras=sorted(p.name for p in bank.iterdir() if p.name not in expected_keys) if bank.is_dir() else []
    images=sum(r["image"]=="verified" for r in rows)
    meshes=sum(r["mesh"]=="verified" for r in rows)
    props=sum(r["kind"]=="prop" for r in rows)
    return {"batch":root.name,"catalog_sha256":identity,"catalog_lock_file_sha256":lock_sha,
            "scope":"raw byte integrity only; run after worker exit for final evidence; no approval",
            "images_verified":images,"images_expected":len(rows),"meshes_verified":meshes,
            "meshes_expected":props,"complete":images==len(rows) and meshes==props and not extras,
            "unexpected_entries":extras,"rows":rows}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("batch",type=Path)
    p.add_argument("--expected-lock-sha256")
    p.add_argument("--require-complete",action="store_true")
    a=p.parse_args()
    result=audit(a.batch,a.expected_lock_sha256)
    print(json.dumps(result,indent=2))
    return int(a.require_complete and not result["complete"])

if __name__=="__main__":
    raise SystemExit(main())
