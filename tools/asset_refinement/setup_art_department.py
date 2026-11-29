"""Portable Art Department setup inventory and explicit single-worker dispatch."""
import argparse
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys

from setup_hardware_plan import available_ram_mib, recommend

ROOT=Path(__file__).resolve().parents[2]
GIB=1024**3
LANES={
    "llm":("tools/asset_refinement/bootstrap_local_llm.py","python",("--install-missing","--accept-model-terms","--local-idle-confirmed")),
    "visual":("tools/visual_studio/run_anubis_visual.sh","bash",("setup","--accept-model-terms")),
    "voice":("tools/voice/bootstrap_voice_cache.py","python",("--install-missing","--accept-model-terms","--local-idle-confirmed")),
    "sfx":("tools/audio/sfx_batch.py","python",("--setup-only","--rights-checked","--local-idle-confirmed")),
    "music":("tools/audio/bootstrap_music_checkpoints.py","python",("--install-missing","--accept-model-terms","--local-idle-confirmed")),
}
DEFAULTS={
    "visual":("ANUBIS_VISUAL_HOME",Path.home()/".local/share/nightgrid-visual-v1"),
    "music":("ANUBIS_MUSIC_HOME",Path.home()/"AI/ACE-Step-1.5"),
}

def disk(path):
    # Do not create paths or measure a missing NAS as the local root volume.
    p=Path(path).expanduser()
    if not p.is_dir():
        return {"state":"missing-or-unavailable"}
    for mount in (Path("/mnt/z"),):
        if (p==mount or mount in p.parents) and not os.path.ismount(mount):
            return {"state":"not-mounted"}
    try:
        return {"state":"available","free_gib":round(shutil.disk_usage(p).free/GIB,2)}
    except OSError:
        return {"state":"unavailable"}

def gpu_inventory():
    binary=shutil.which("nvidia-smi")
    if not binary and Path("/usr/lib/wsl/lib/nvidia-smi").is_file():
        binary="/usr/lib/wsl/lib/nvidia-smi"
    if not binary:
        return []
    try:
        result=subprocess.run([binary,"--query-gpu=name,memory.total,memory.free",
            "--format=csv,noheader,nounits"],capture_output=True,text=True,timeout=5,check=True)
        rows=[]
        for line in result.stdout.splitlines():
            name,total,free=(x.strip() for x in line.rsplit(",",2))
            if 0<=int(free)<=int(total) and int(total)>0:
                rows.append({"name":name,"total_mib":int(total),"free_mib":int(free)})
        return rows
    except (OSError,ValueError,subprocess.SubprocessError):
        return []

def inventory(root=ROOT, gpu=gpu_inventory):
    lanes={}
    for name,(relative,kind,_) in LANES.items():
        path=root/relative
        state="available" if path.is_file() else "not-integrated"
        # Visual script predates its new explicit setup mode. Do not expose
        # legacy generation as an install operation.
        if name=="visual" and state=="available" and "--accept-model-terms" not in path.read_text(encoding="utf-8"):
            state="setup-not-integrated"
        if name=="sfx" and state=="available" and "--setup-only" not in path.read_text(encoding="utf-8"):
            state="setup-not-integrated"
        lanes[name]={"entry":relative,"state":state,"interpreter":kind}
    homes={n:Path(os.environ.get(key,str(default))).expanduser() for n,(key,default) in DEFAULTS.items()}
    # Preserve the proven Anubis cache if the legacy default has not been overridden.
    legacy=Path.home()/".local/share/nightgrid-visual-py311"
    if "ANUBIS_VISUAL_HOME" not in os.environ and (legacy/"setup-v1.ok").is_file():
        homes["visual"]=legacy
    rows=gpu()
    ram=available_ram_mib()
    return {"schema":1,"platform":platform.system(),"python":platform.python_version(),
        "tools":{n:bool(shutil.which(n)) for n in ("git","bash","flock","ollama","blender","godot","ffmpeg","ffprobe","uv")},
        "gpu":rows,"available_ram_mib":ram,"advisory_plan":recommend(rows,ram),"cache_paths":{n:{"path":str(p),**disk(p)} for n,p in homes.items()},
        "storage":{"checkout":disk(root),"nas":disk("/mnt/z")},
        "workers":lanes,"production_enabled":False,
        "note":"Tool presence and GPU telemetry are not dependency compatibility, model readiness or license clearance."}

def command(root,worker,interpreter,extra):
    relative,kind,flags=LANES[worker]
    state=inventory(root,gpu=lambda:[])["workers"][worker]["state"]
    if state!="available":
        raise ValueError("Worker setup is not integrated in this checkout: "+worker)
    if kind=="bash":
        if os.name=="nt":
            raise ValueError("Run visual setup inside Linux/WSL")
        if interpreter:
            raise ValueError("Visual setup uses Bash and ANUBIS_VISUAL_PYTHON")
        if extra:
            raise ValueError("Visual setup accepts configuration through environment variables only")
        exe=shutil.which("bash")
        if not exe:
            raise ValueError("Bash unavailable")
    else:
        if not interpreter and worker!="llm":
            raise ValueError("Specify the existing dedicated worker Python with --python")
        # Preserve the selected venv entry point: resolving its symlink can
        # bypass pyvenv.cfg and silently use the system Python instead.
        exe=os.path.abspath(os.path.expanduser(interpreter)) if interpreter else sys.executable
        if not Path(exe).is_file():
            raise ValueError("Interpreter not found")
    # No shell expansion. Extra values are passed only to the selected setup CLI.
    # Reject option overrides of the explicitly fixed setup mode and attestations.
    if any(x.split("=",1)[0] in {"--execute","--setup-only","--install-missing","--accept-model-terms",
            "--rights-checked","--local-idle-confirmed","--help","-h"} for x in extra):
        raise ValueError("Setup mode flags are supplied by this dispatcher")
    return [exe,str(root/relative),*flags,*extra]

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--worker",choices=tuple(LANES))
    p.add_argument("--python",help="Existing dedicated worker interpreter")
    p.add_argument("--apply",action="store_true")
    p.add_argument("--accept-model-terms",action="store_true")
    p.add_argument("--local-idle-confirmed",action="store_true")
    p.add_argument("worker_args",nargs=argparse.REMAINDER)
    a=p.parse_args()
    try:
        if not a.apply:
            if a.worker or a.python or a.worker_args:
                p.error("Use --apply for explicit single-worker dispatch; default is read-only inventory")
            print(json.dumps(inventory(),indent=2))
            return 0
        if not (a.worker and a.accept_model_terms and a.local_idle_confirmed):
            p.error("--apply requires one worker, reviewed model terms, and idle confirmation")
        extra=a.worker_args[1:] if a.worker_args[:1]==["--"] else a.worker_args
        argv=command(ROOT,a.worker,a.python,extra)
        return subprocess.run(argv,cwd=ROOT,check=False).returncode
    except (OSError,ValueError,KeyError,subprocess.SubprocessError) as e:
        p.exit(2,"Setup stopped: "+str(e)+"\n")

if __name__=="__main__":
    sys.exit(main())
