"""Explicit missing-only ACE-Step checkpoint provisioning; no inference."""
import argparse
import fcntl
import json
from pathlib import Path
import re
import shutil
from nightgrid_music_batch import PROFILES

GIB=1024**3
MAIN="ACE-Step/Ace-Step1.5"
SHARED={"vae","Qwen3-Embedding-0.6B","acestep-v15-turbo","acestep-5Hz-lm-1.7B"}
ALLOWANCE={"vae":5,"Qwen3-Embedding-0.6B":5,"acestep-v15-turbo":12,
    "acestep-v15-sft":12,"acestep-5Hz-lm-0.6B":5,"acestep-5Hz-lm-1.7B":8,"acestep-5Hz-lm-4B":14}


def required(profile):
    p=PROFILES[profile]
    return tuple(dict.fromkeys((p["dit"],p["lm"],"vae","Qwen3-Embedding-0.6B")))


def source(name):
    return (MAIN,[name+"/**"]) if name in SHARED else ("ACE-Step/"+name,None)


def weights_present(folder):
    if not folder.is_dir():
        return False
    weights=list(folder.rglob("*.safetensors"))
    if not weights or any(not p.is_file() or p.stat().st_size==0 for p in weights):
        return False
    try:
        for index in folder.rglob("*.safetensors.index.json"):
            mapping=json.loads(index.read_text())["weight_map"]
            if not mapping or not isinstance(mapping,dict):
                return False
            for name in set(mapping.values()):
                if not isinstance(name,str) or not re.fullmatch(r"[A-Za-z0-9_.-]+[.]safetensors",name):
                    return False
                p=index.parent/name
                if not p.is_file() or p.stat().st_size==0:
                    return False
    except (OSError,ValueError,KeyError,TypeError):
        return False
    return True


def plan(root,profile):
    rows=[]
    for name in required(profile):
        target=root/name
        state=("primary-weights-present" if weights_present(target) else
               "partial-existing" if target.exists() or target.is_symlink() else "missing")
        repo,patterns=source(name)
        rows.append({"component":name,"state":state,"repository":repo,
                     "allow_patterns":patterns,"allowance_gib":ALLOWANCE[name]})
    return rows


def provision(root,profile,resolve,download,free):
    rows=plan(root,profile)
    if any(r["state"]=="partial-existing" for r in rows):
        raise ValueError("Incomplete existing checkpoint; inspect or repair explicitly before setup")
    missing=[r for r in rows if r["state"]=="missing"]
    if not missing:
        return rows
    if free(root)<(25+sum(r["allowance_gib"] for r in missing))*GIB:
        raise ValueError("Insufficient checkpoint storage allowance plus reserve")
    staging=root/".nightgrid-bootstrap"
    staging.mkdir(exist_ok=True)
    # Persist repo revision before each download. Never overwrite existing
    # checkpoints. Interrupted staging can be resumed with the same identity.
    for row in missing:
        name=row["component"]
        if free(root)<(25+row["allowance_gib"])*GIB:
            raise ValueError("Checkpoint storage reserve would be breached")
        repo=row["repository"]
        pin=staging/(repo.replace("/","--")+".revision")
        if pin.exists():
            revision=pin.read_text().strip()
        else:
            revision=resolve(repo)
            if not isinstance(revision,str) or not re.fullmatch(r"[0-9a-f]{40}",revision):
                raise ValueError("Could not resolve immutable checkpoint revision")
            with pin.open("x") as handle:
                handle.write(revision+"\n")
        if not re.fullmatch(r"[0-9a-f]{40}",revision):
            raise ValueError("Invalid saved checkpoint revision")
        work=staging/(name+"-"+revision)
        work.mkdir(exist_ok=True)
        download(repo,revision,work,row["allow_patterns"])
        candidate=work/name if repo==MAIN else work
        if not weights_present(candidate) or free(root)<25*GIB:
            raise ValueError("Incomplete download or disk reserve breached: "+name)
        target=root/name
        if target.exists() or target.is_symlink():
            raise FileExistsError("Checkpoint appeared during setup; refusing replacement")
        candidate.rename(target)
    result=plan(root,profile)
    if any(r["state"]!="primary-weights-present" for r in result):
        raise ValueError("Final checkpoint audit failed")
    return result


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--home",type=Path,required=True,help="Existing ACE-Step checkout")
    p.add_argument("--profile",choices=tuple(PROFILES),default="studio")
    p.add_argument("--install-missing",action="store_true")
    p.add_argument("--accept-model-terms",action="store_true")
    p.add_argument("--local-idle-confirmed",action="store_true")
    a=p.parse_args()
    try:
        home=a.home.expanduser().resolve(strict=True)
        if not (home/"acestep").is_dir():
            raise ValueError("Use existing upstream ACE-Step checkout")
        root=home/"checkpoints"
        if a.install_missing:
            if not a.accept_model_terms or not a.local_idle_confirmed:
                p.error("Explicit model terms and idle confirmation required")
            from huggingface_hub import HfApi,snapshot_download
            # Same per-user lock as the actual generation runner.
            with (Path.home()/".nightgrid-music.lock").open("a") as lock:
                fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
                root.mkdir(exist_ok=True)
                api=HfApi()
                rows=provision(root,a.profile,lambda repo:api.model_info(repo).sha,
                    lambda repo,revision,work,patterns:snapshot_download(repo,revision=revision,
                        local_dir=str(work),allow_patterns=patterns),
                    lambda path:shutil.disk_usage(path).free)
        else:
            rows=plan(root,a.profile)
        print(json.dumps({"profile":a.profile,"checkpoints":rows,"production_enabled":False,
            "note":"Primary weight audit, not full offline initialization or rights clearance."},indent=2))
    except (OSError,ValueError,KeyError,TypeError,ImportError,RuntimeError) as e:
        p.exit(2,"Music bootstrap stopped: "+str(e)+"\n")


if __name__=="__main__":
    main()
