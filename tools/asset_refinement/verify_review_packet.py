"""Read-only, bounded integrity verification of an existing studio review ZIP."""
import argparse
import json
from pathlib import Path
import re
import zipfile
import stat
from review_packet import digest, valid_id, HEX, KEY, PAGE, DEFAULT_LIMIT

REVIEW = re.compile(r"(refined|previews)/review-(128|1024)\.json")
MANIFEST = re.compile(r"(refined|previews)/([^/]+)/([a-f0-9]{64})/(refinement|preview)\.json")

def allowed(name):
    if name in ("packet.json", "sheets/index.json"):
        return True
    if REVIEW.fullmatch(name):
        return True
    if name.startswith("sheets/"):
        return PAGE.fullmatch(name[7:]) is not None
    m = MANIFEST.fullmatch(name)
    return bool(m and KEY.fullmatch(m[2]) and ".." not in m[2] and
                (m[1], m[4]) in (("refined","refinement"),("previews","preview")))

def unique_pairs(pairs):
    result = {}
    for k, v in pairs:
        if k in result:
            raise ValueError("Duplicate JSON key: " + k)
        result[k] = v
    return result

def verify_bindings(z, files, size, count, partial, candidates):
    def read(name):
        if name not in files:
            raise ValueError("Missing referenced packet member: "+name)
        return json.loads(z.read(name),object_pairs_hook=unique_pairs)

    rn=f"refined/review-{size}.json"
    pn=f"previews/review-{size}.json"
    review, preview=read(rn),read(pn)
    if (review.get("schema")!=1 or review.get("status")!="unapproved"
            or review.get("bake_size")!=size or preview.get("schema")!=1
            or preview.get("scope")!="Blender preview only"
            or preview.get("partial") is not partial):
        raise ValueError("Review index schema mismatch")
    versions={}
    for row in review["rows"]:
        key=valid_id(row["candidate"],KEY)
        for version in row.get("versions",[]):
            sig=valid_id(version["signature"],HEX)
            ident=(key,sig)
            if row["status"]!="review-required" or ident in versions or len(versions)>=count:
                raise ValueError("Duplicate or excessive indexed refinement")
            name=f"refined/{key}/{sig}/refinement.json"
            if files.get(name)!=valid_id(version["manifest_sha256"],HEX):
                raise ValueError("Refinement index binding mismatch")
            versions[ident]=name
    if len(versions)!=count:
        raise ValueError("Refinement index coverage mismatch")
    seen=set()
    used={rn,pn,"sheets/index.json"}
    selected=[]
    for row in preview["rows"]:
        key=valid_id(row["candidate"],KEY)
        sig=valid_id(row["refinement"],HEX)
        pid=valid_id(row["preview"],HEX)
        ident=(key,sig)
        if ident in seen or ident not in versions or row["status"]!="review-only":
            raise ValueError("Preview index coverage mismatch")
        seen.add(ident)
        rname=versions[ident]
        pname=f"previews/{key}/{pid}/preview.json"
        if files.get(pname)!=valid_id(row["manifest_sha256"],HEX):
            raise ValueError("Preview index binding mismatch")
        manifest,pinfo=read(rname),read(pname)
        settings=pinfo["settings"]
        glb=valid_id(manifest["outputs"]["lod0.glb"]["sha256"],HEX)
        if (manifest["candidate"]!=key or manifest["settings"]["bake_size"]!=size
                or pinfo["status"]!="review-only" or settings["candidate"]!=key
                or settings["refinement"]!=sig or settings["manifest_sha256"]!=files[rname]
                or settings["glb_sha256"]!=glb):
            raise ValueError("Preview/refinement binding mismatch")
        used.update((rname,pname))
        if key in candidates:
            selected.append({"candidate":key,"refinement":sig,"preview":pid,
                             "refinement_sha256":files[rname],"preview_sha256":files[pname],
                             "lod0_sha256":glb})
    if seen!=set(versions):
        raise ValueError("Preview index coverage mismatch")
    sheets=read("sheets/index.json")
    pages=sheets["pages"]
    expected={n[7:] for n in files if n.startswith("sheets/page-")}
    if (sheets["scope"]!="review-only" or sheets["source_sha256"]!=files[pn]
            or set(pages)!=expected or any(files["sheets/"+n]!=v for n,v in pages.items())):
        raise ValueError("Contact sheet index binding mismatch")
    used.update("sheets/"+n for n in pages)
    if used!=set(files):
        raise ValueError("Unreferenced packet members")
    if set(candidates)-{row["candidate"] for row in selected}:
        raise ValueError("Requested candidate not present in verified packet")
    return selected

def verify(path, limit=DEFAULT_LIMIT, candidates=()):
    candidates={valid_id(key,KEY) for key in candidates}
    if not 0 < limit <= 200*1024**2 or path.stat().st_size > limit:
        raise ValueError("Review packet size limit exceeded")
    with zipfile.ZipFile(path) as z:
        infos = z.infolist()
        names = [i.filename for i in infos]
        if len(names) != len(set(names)) or len(names)>20000:
            raise ValueError("Duplicate or excessive archive members")
        if any(not allowed(i.filename) or i.is_dir() or i.flag_bits & 1 or
               stat.S_ISLNK(i.external_attr >> 16) for i in infos):
            raise ValueError("Unexpected or unsafe archive member")
        # Export limits payload bytes; allow bounded packet metadata overhead.
        if sum(i.file_size for i in infos)>limit+2*1024**2:
            raise ValueError("Expanded review packet size limit exceeded")
        if "packet.json" not in names or z.getinfo("packet.json").file_size>2*1024**2:
            raise ValueError("Missing or oversized packet index")
        index=json.loads(z.read("packet.json"),object_pairs_hook=unique_pairs)
        size=index.get("bake_size")
        versions=index.get("versions")
        if (index.get("schema")!=1 or index.get("status")!="review-only" or
            size not in (128,1024) or type(versions) is not int or versions<=0 or
            type(index.get("partial")) is not bool or (size==1024 and index["partial"])):
            raise ValueError("Unexpected packet schema")
        files=index.get("files")
        if not isinstance(files,dict) or set(files)!=set(names)-{"packet.json"}:
            raise ValueError("Packet member list mismatch")
        if sum(z.getinfo(n).file_size for n in files)>limit:
            raise ValueError("Expanded review payload size limit exceeded")
        for name, expected in files.items():
            if digest(z.read(name)) != valid_id(expected,HEX):
                raise ValueError("Packet hash mismatch: "+name)
        # Bound the claimed count by actual archive members before allocating pages.
        if versions > len(files) // 2:
            raise ValueError("Manifest count mismatch")
        required={f"refined/review-{size}.json",f"previews/review-{size}.json","sheets/index.json"}
        pages={f"sheets/page-{i:03d}.jpg" for i in range(1,(versions+7)//8+1)}
        if not required|pages <= set(files):
            raise ValueError("Missing packet review or sheet files")
        if {n for n in files if n.startswith("sheets/page-")}!=pages:
            raise ValueError("Unexpected sheet coverage")
        manifests=[MANIFEST.fullmatch(n) for n in files if MANIFEST.fullmatch(n)]
        if sum(m[1]=="refined" for m in manifests)!=versions or sum(m[1]=="previews" for m in manifests)!=versions:
            raise ValueError("Manifest count mismatch")
        if set(files) != required|pages|{m[0] for m in manifests}:
            raise ValueError("Unexpected review packet member")
        selected=verify_bindings(z,files,size,versions,index["partial"],candidates)
        result={"status":"integrity-verified","scope":"archive integrity and internal bindings only; not asset approval or source authenticity",
                "versions":versions,"pages":len(pages),"bake_size":size,"partial":index["partial"],
                "members":len(files)}
        if candidates:
            result["selected"]=selected
        return result

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("packet",type=Path)
    p.add_argument("--max-mib",type=int,default=50)
    p.add_argument("--candidate",action="append",default=[],help="Exact candidate key; list all matching refinement versions")
    a=p.parse_args()
    print(json.dumps(verify(a.packet,a.max_mib*1024**2,a.candidate),indent=2))

if __name__=="__main__":
    main()
