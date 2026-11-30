"""Explicitly approved Windows HQ bake campaign. No Git publication."""
import argparse
import hashlib
import json
import math
import struct
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import uuid
import zipfile

ROOT=Path(__file__).resolve().parents[3]
HERE=Path(__file__).resolve().parent
JOBS=[("architectural-fitout",0),("architectural-lit",0)]+[(f"floor-{n}",n) for n in (-1,1,2,3,4,13)]
FURNISHED_JOB=("architectural-furnished",0)
FURNISHED_SCENE="scenes/synaxis/campus_furnishings.tscn"
FURNISHED_INVENTORY="furnishings_inventory.json"
# Reviewed runtime public-arrival builder order. Each opaque primitive has
# one receiver. Preserve the 115 earlier annex/core receivers as well.
PUBLIC_RECEPTION_PARTS=(
    "PublicSecurityCounter","PublicSecurityWorktop","PublicSecurityKick",
    "SecurityScreenHousing","SecurityScreenStand","SecurityKeyboard",
    "SecurityMousePad","SecurityMouse","SecurityBadgeDock",
    "SecurityBadgeDockFace","SecurityCableDuct","SecurityPanelJoint",
    "SecurityPanelJoint","SecurityGuardAccess","SecurityAccessPull",
    "PublicBenchSupport","PublicBenchSupport","PublicBenchSeat","PublicBenchBack",
)
PUBLIC_RECEPTION_SOURCES={f"Reception_{part}_{i}" for i,part in enumerate(PUBLIC_RECEPTION_PARTS)}
FURNISHED_PRIOR_COUNT=115
FURNISHED_TOTAL_COUNT=348
FURNISHED_PROBES=14

def campaign_jobs(include_furnished=False):
    # Keep the existing eight-job contract intact; experimental job is last.
    return JOBS+[FURNISHED_JOB] if include_furnished else list(JOBS)

CAMPUS_HASH="194345a9499e351cadcdbbb36860118f979d28e90869f3a62579fdaeaf7221f8"
LAYOUT_HASH="6e38fc434db3d8012cc21585928caa3b0417ac7c2d384e18634a54fd386e5bc9"
TERMINAL={"validated-candidate","quality-rejected"}

def sha(path):
    with path.open("rb") as stream:
        digest=hashlib.sha256()
        for block in iter(lambda:stream.read(1024*1024),b""):
            digest.update(block)
        return digest.hexdigest()

def load(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))

def checked(root, relative, expected=None):
    relative=Path(relative)
    if relative.is_absolute() or '..' in relative.parts:
        raise ValueError('Unsafe relative evidence path: '+str(relative))
    path=root/relative
    if not path.is_file() or path.is_symlink() or root not in path.resolve().parents:
        raise ValueError("Unsafe or missing evidence: "+str(relative))
    if expected is not None and sha(path)!=expected:
        raise ValueError("Evidence checksum mismatch: "+str(relative))
    return path

def check_png(path):
    with path.open('rb') as stream:
        header=stream.read(24)
    if len(header)!=24 or header[:8]!=b'\x89PNG\r\n\x1a\n' or header[8:16]!=b'\x00\x00\x00\x0dIHDR' or struct.unpack('>II',header[16:24])!=(1920,1080):
        raise ValueError('Invalid native capture dimensions: '+str(path))

def verify_furnished(project, inputs):
    """Reject a partial or mismatched furniture inventory before native bake."""
    if inputs.get("experiment")!="architectural-furnished" or inputs.get("profile")!="synaxis-campus":
        raise ValueError("Expected furnished campus inputs")
    dependencies=inputs["dependencies"]
    report=load(checked(project,FURNISHED_INVENTORY,dependencies[FURNISHED_INVENTORY]))
    checked(project,FURNISHED_SCENE,dependencies[FURNISHED_SCENE])
    receivers=report["receivers"]
    if report.get("status")!="unbaked-candidate" or receivers!=inputs.get("furniture_inventory"):
        raise ValueError("Furnished receiver hierarchy differs from staged inputs")
    public=[v["source"] for v in receivers.values() if v["source"].startswith("Reception_")]
    nonpublic=len(receivers)-len(public)
    if any(v.startswith("Reception_SecurityScreen_") for v in public):
        raise ValueError("Dynamic reception display cannot be a static receiver")
    if (nonpublic!=FURNISHED_PRIOR_COUNT or set(public)!=PUBLIC_RECEPTION_SOURCES
        or len(public)!=len(PUBLIC_RECEPTION_SOURCES)
        or report.get("reception_count")!=len(PUBLIC_RECEPTION_SOURCES)
        or inputs.get("receivers")!=FURNISHED_TOTAL_COUNT or inputs.get("probes")!=FURNISHED_PROBES):
        raise ValueError("Furnished inventory differs from reviewed 115 + 19 receivers / 348 total / 14 probes")
    return report

def import_furnished_checkout(godot, log):
    # Export uses imported chair/office assets; never trust stale .godot
    # contents from an earlier campaign. The post-import guard checks Git.
    with log.open("x",encoding="utf-8") as stream:
        subprocess.run([str(godot),"--headless","--editor","--path",str(ROOT),"--import"],
                       stdout=stream,stderr=subprocess.STDOUT,check=True,timeout=900,cwd=ROOT)
    if re.search(r"SCRIPT ERROR:|Parse Error:|ERROR:",log.read_text(encoding="utf-8",errors="replace")):
        raise ValueError("Furnished checkout import failed; inspect "+str(log))

def evidence(project, status):
    """Validate inventory, reported arithmetic and checksums, not pixel luminance."""
    inputs=load(checked(project,"inputs.json"))
    result=load(checked(project,"bake-result.json"))
    if result["status"]!="candidate-only" or result["scene"]!=inputs["scene"] or result["users"]!=inputs["receivers"]:
        raise ValueError("Bake result differs from staged inventory")
    if result.get("renderer")!="forward_plus" or result.get("quality")!="high":
        raise ValueError("Unexpected native bake settings")
    files={"inputs.json","bake-result.json"}
    valid=None
    if status=="validated-candidate":
        valid=load(checked(project,"validated-bake.json"))
        if valid.get("status")!="candidate-only" or valid.get("result")!=result:
            raise ValueError("Validated manifest does not describe this bake")
        files.add("validated-bake.json")
    elif status!="quality-rejected":
        raise ValueError("Unknown review status")
    directory=valid["evidence"] if valid else "evidence"
    if Path(directory).name!=directory:
        raise ValueError("Unsafe evidence directory")
    diag=f"{directory}/diagnostic.json"
    report=load(checked(project,diag))
    files.add(diag)
    if report["receivers"]!=inputs["receivers"] or len(report["probes"])!=inputs["probes"] or report["staged_scene_sha256"]!=inputs["unbaked_scene_sha256"]:
        raise ValueError("Diagnostic inventory mismatch")
    if report.get("driver")!="vulkan" or "RTX 3060" not in report.get("adapter","") or not report.get("godot","").startswith("4.7.2"):
        raise ValueError("Native capture adapter/driver/engine mismatch")
    if report.get("experiment")!=inputs.get("experiment"):
        raise ValueError("Experiment mismatch")
    profile=inputs["profile"]
    if profile=="synaxis-workfloor":
        inv="receiver_inventory.json"
        if report.get("level")!=inputs.get("level") or report.get("inventory_sha256")!=inputs["dependencies"][inv]:
            raise ValueError("Workfloor provenance mismatch")
        checked(project,inv,report["inventory_sha256"])
        script="tools/lighting/capture_synaxis_workfloor.gd"
    elif profile=="synaxis-campus":
        if report.get("shell_sha256")!=inputs.get("campus_shell_sha256"):
            raise ValueError("Campus provenance mismatch")
        checked(project,"campus_layout.json",inputs["dependencies"]["campus_layout.json"])
        script="tools/lighting/capture_synaxis_campus.gd"
        if inputs.get("experiment")=="architectural-furnished":
            verify_furnished(project,inputs)
            files.update((FURNISHED_INVENTORY,FURNISHED_SCENE))
    else:
        raise ValueError("Unknown staged profile")
    if report.get("capture_script_sha256")!=inputs["dependencies"][script]:
        raise ValueError("Capture script provenance mismatch")
    checked(project,script,report["capture_script_sha256"])
    files.add(script)
    minimum=1/255
    if not math.isfinite(report["minimum_lower_gain"]) or abs(report["minimum_lower_gain"]-minimum)>1e-10:
        raise ValueError("Acceptance threshold changed")
    rejected=[]
    for name,probe in report["probes"].items():
        if not re.fullmatch(r"[A-Za-z0-9_]+",name):
            raise ValueError("Unsafe witness name")
        views=probe["views"]
        if set(views)!={"baked","realtime_only","visibility_control"}:
            raise ValueError("Incomplete witness set")
        for mode,view in views.items():
            relative=f"{directory}/{name}_{mode}.png"
            check_png(checked(project,relative,view["sha256"]))
            if any(not math.isfinite(view[k]) or not 0<=view[k]<=1 for k in ("lower","center")):
                raise ValueError("Invalid luminance sample")
            files.add(relative)
        gain=views["baked"]["lower"]-views["realtime_only"]["lower"]
        visible=views["visibility_control"]["lower"]>.8 and views["visibility_control"]["center"]>.8
        if not math.isfinite(probe["lower_gain"]) or abs(gain-probe["lower_gain"])>1e-8 or visible!=probe["visibility_ok"]:
            raise ValueError("Witness arithmetic mismatch")
        if not visible or gain<=minimum or views["baked"]["sha256"]==views["realtime_only"]["sha256"]:
            rejected.append(name)
    if set(rejected)!=set(report["rejected"]) or bool(rejected)!=(status=="quality-rejected"):
        raise ValueError("Quality classification mismatch")
    for view in report.get("context_gallery",{}).values():
        name=view["file"]
        if Path(name).name!=name:
            raise ValueError("Invalid context filename")
        relative=f"{directory}/{name}"
        check_png(checked(project,relative,view["sha256"]))
        files.add(relative)
    if valid:
        passing=f"{directory}/pilot.json"
        if load(checked(project,passing))!=report:
            raise ValueError("Passing report differs from diagnostic")
        files.add(passing)
    scene=Path(inputs["scene"])
    if scene.as_posix() not in ("scenes/synaxis/workfloor.tscn","scenes/synaxis/ground_envelope.tscn"):
        raise ValueError("Unknown scene")
    checked(project,scene,report["baked_scene_sha256"])
    files.add(scene.as_posix())
    if valid:
        for item in valid["outputs"]:
            if Path(item["file"]).name!=item["file"]:
                raise ValueError("Unsafe atlas output name")
            relative=(scene.parent/item["file"]).as_posix()
            file=checked(project,relative,item["sha256"])
            if file.stat().st_size!=item["bytes"]:
                raise ValueError("Atlas size mismatch")
            files.add(relative)
    else:
        for ext in (".exr",".lmbake"):
            relative=scene.with_suffix(ext).as_posix()
            checked(project,relative)
            files.add(relative)
    if not any(n.endswith(".exr") for n in files) or not any(n.endswith(".lmbake") for n in files):
        raise ValueError("Missing atlas output")
    for relative in ("receiver_inventory.json","campus_layout.json"):
        if (project/relative).is_file():
            files.add(relative)
    for log in project.glob("*.log"):
        if log.is_file() and not log.is_symlink():
            files.add(log.name)
    for relative in list(files):
        if (project/(relative+".import")).is_file():
            files.add(relative+".import")
    return sorted(files)

def package(project,status):
    files=evidence(project,status)
    output=project.with_name(project.name+"-review.zip")
    with zipfile.ZipFile(output,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as archive:
        for name in files:
            archive.write(checked(project,name),name)
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None or sorted(archive.namelist())!=files:
            raise ValueError("Archive integrity failure")
    return output

def save(path,data):
    temp=path.with_suffix(".tmp")
    with temp.open("w",encoding="utf-8") as stream:
        json.dump(data,stream,indent=2)
        stream.write("\n")
        stream.flush()
        os.fsync(stream.fileno())
    os.replace(temp,path)

def guard(args,pins):
    revision=subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
    if revision!=pins["revision"]:
        raise ValueError("Checkout revision changed")
    subprocess.run(["git","-C",str(ROOT),"diff","--quiet","HEAD","--","scripts","tools/lighting","assets","scenes","project.godot"],check=True)
    if sha(args.campus/"ground_envelope_campus_candidate.glb")!=CAMPUS_HASH or sha(args.campus/"campus_layout.json")!=LAYOUT_HASH or sha(args.godot)!=pins["godot_sha256"]:
        raise ValueError("Pinned input changed")
    tasks=subprocess.check_output(["tasklist","/FO","CSV","/NH"],text=True,errors="replace").lower()
    if any(line.lstrip('"').startswith(("godot","blender")) for line in tasks.splitlines()):
        raise ValueError("Close other Godot and Blender processes")
    temp=subprocess.check_output(["nvidia-smi","--query-gpu=temperature.gpu","--format=csv,noheader,nounits"],text=True).strip()
    if not temp.isdigit() or not 0<int(temp)<85:
        raise ValueError("Unsafe or unavailable GPU telemetry")
    for drive,reserve in (("C:/",25),("Z:/",10)):
        if shutil.disk_usage(drive).free<reserve*1024**3:
            raise ValueError("Storage reserve breached: "+drive)

def run(args):
    if os.name!="nt" or not args.approved:
        raise ValueError("Native Windows only; explicitly approve reviewed revision tonight")
    if not re.fullmatch(r"[0-9a-f]{40}",args.revision):
        raise ValueError("Pin full reviewed revision")
    for key in ("godot","campus","out"):
        setattr(args,key,getattr(args,key).resolve())
    if args.out==ROOT or ROOT in args.out.parents or args.out in ROOT.parents or args.out==args.campus or args.campus in args.out.parents or args.out in args.campus.parents:
        raise ValueError("Use a separate new campaign directory")
    pins={"revision":args.revision,"godot_sha256":sha(args.godot),"campus_sha256":CAMPUS_HASH,"layout_sha256":LAYOUT_HASH}
    jobs=campaign_jobs(args.include_furnished)
    # This host-local lease serializes only this entry point. No competing
    # art department GPU work may be running in Windows or WSL.
    import msvcrt
    lock=Path(tempfile.gettempdir())/"nightgrid-hq-native-campaign.lock"
    with lock.open("a+b") as handle:
        if handle.tell()==0:
            handle.write(b"0"); handle.flush()
        handle.seek(0)
        msvcrt.locking(handle.fileno(),msvcrt.LK_NBLCK,1)
        try:
            guard(args,pins)
            path=args.out/"campaign.json"
            if args.resume:
                ledger=load(path)
                if ledger["schema"]!=2 or ledger["pins"]!=pins or [(j["id"],j["floor"]) for j in ledger["jobs"]]!=jobs:
                    raise ValueError("Pinned campaign contract changed")
            else:
                args.out.mkdir(parents=True,exist_ok=False)
                ledger={"schema":2,"pins":pins,"jobs":[{"id":name,"floor":floor,"status":"pending","attempts":[]} for name,floor in jobs]}
                save(path,ledger)
            for job in ledger["jobs"]:
                guard(args,pins)
                if job["status"] in TERMINAL:
                    archive=checked(args.out,job["archive"],job["archive_sha256"])
                    attempt=job["attempts"][-1]
                    if not re.fullmatch(re.escape(job["id"])+r"-[0-9a-f]{32}",attempt):
                        raise ValueError("Invalid attempt identity")
                    project=args.out/attempt
                    if sha(checked(project,"inputs.json"))!=job["inputs_sha256"]:
                        raise ValueError("Staged input manifest changed after acceptance")
                    evidence(project,job["status"])
                    if job["id"]==FURNISHED_JOB[0]:
                        checked(args.out,job["checkout_import_log"],job["checkout_import_sha256"])
                    if not archive.is_file():
                        raise ValueError("Archived review missing")
                    continue
                attempt=job["id"]+"-"+uuid.uuid4().hex
                project=args.out/attempt
                job["attempts"].append(attempt)
                job["status"]="staging"
                save(path,ledger)
                try:
                    if job["floor"]==0:
                        command=[sys.executable,str(HERE/"prepare_campus.py"),"--campus",str(args.campus),"--out",str(project),"--experiment",job["id"]]
                        if job["id"]==FURNISHED_JOB[0]:
                            import_log=args.out/(attempt+"-checkout-import.log")
                            import_furnished_checkout(args.godot,import_log)
                            job["checkout_import_log"]=import_log.name
                            job["checkout_import_sha256"]=sha(import_log)
                            save(path,ledger)
                            guard(args,pins)
                            command.extend(["--godot",str(args.godot)])
                    else:
                        command=[sys.executable,str(HERE/"prepare_workfloor.py"),"--godot",str(args.godot),"--level",str(job["floor"]),"--out",str(project)]
                    subprocess.run(command,check=True,timeout=1200,cwd=ROOT)
                    if job["id"]==FURNISHED_JOB[0]:
                        verify_furnished(project,load(checked(project,"inputs.json")))
                    guard(args,pins)
                    job["inputs_sha256"]=sha(checked(project,"inputs.json"))
                    job["status"]="baking"
                    save(path,ledger)
                    code=subprocess.run(["powershell.exe","-NoProfile","-File",str(HERE/"run_pilot.ps1"),"-Godot",str(args.godot),"-Project",str(project)],cwd=ROOT).returncode
                    if code not in (0,42):
                        raise RuntimeError(f"Native pilot exit {code}")
                    if sha(checked(project,"inputs.json"))!=job["inputs_sha256"]:
                        raise ValueError("Input manifest changed during bake")
                    status="validated-candidate" if code==0 else "quality-rejected"
                    job["status"]="packaging"
                    save(path,ledger)
                    archive=package(project,status)
                    job.update(status=status,archive=archive.name,archive_sha256=sha(archive))
                    save(path,ledger)
                except Exception as error:
                    job.update(status="infrastructure-failed",error=str(error))
                    save(path,ledger)
                    raise
            return 42 if any(j["status"]!="validated-candidate" for j in ledger["jobs"]) else 0
        finally:
            handle.seek(0)
            msvcrt.locking(handle.fileno(),msvcrt.LK_UNLCK,1)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",type=Path,required=True)
    p.add_argument("--campus",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--revision",required=True)
    p.add_argument("--approved",action="store_true")
    p.add_argument("--resume",action="store_true")
    p.add_argument("--include-furnished",action="store_true",help="Only after reviewed furnished import/reload CI; requires a new ledger or matching resume scope")
    raise SystemExit(run(p.parse_args()))
