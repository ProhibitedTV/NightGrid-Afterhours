"""Read-only pinned speech cache audit; explicit missing-only acquisition."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

import anubis

GIB = 1024**3
ALLOWANCE = {"design": 8, "base": 8, "asr": 2}


def model_files(role, directory):
    """Check essential files, including all shards named by the model index."""
    root = Path(directory)
    if not root.is_dir():
        return False
    def present(name):
        p = root / name
        return p.is_file() and p.stat().st_size > 0
    if not present("config.json"):
        return False
    if role == "asr":
        return present("model.bin") and present("tokenizer.json")
    if present("model.safetensors"):
        return True
    if not present("model.safetensors.index.json"):
        return False
    try:
        weights = json.loads((root/"model.safetensors.index.json").read_text())["weight_map"]
        return bool(weights) and all(isinstance(n,str) and
            re.fullmatch(r"[A-Za-z0-9_.-]+[.]safetensors",n) and present(n)
            for n in set(weights.values()))
    except (OSError,ValueError,KeyError,TypeError):
        return False


def inspect(pins, roles, snapshot):
    report={}
    for role in roles:
        rec=pins[role]
        path=snapshot(rec,True)
        report[role]={"repo":rec["repo"],"revision":rec["revision"],
                      "state":"essential-files-present" if path and model_files(role,path) else "missing-or-incomplete"}
    return report


def provision(pins, roles, snapshot, free):
    report=inspect(pins,roles,snapshot)
    missing=[r for r in roles if report[r]["state"]!="essential-files-present"]
    if missing and free() < (25+sum(ALLOWANCE[r] for r in missing))*GIB:
        raise ValueError("Insufficient cache-volume space including 25 GiB reserve")
    for role in missing:
        if free() < (25+ALLOWANCE[role])*GIB:
            raise ValueError("Storage allowance breached")
        path=snapshot(pins[role],False)
        if not path or not model_files(role,path) or free()<25*GIB:
            raise ValueError("Incomplete model cache or reserve breached: "+role)
    report=inspect(pins,roles,snapshot)
    if any(row["state"]!="essential-files-present" for row in report.values()):
        raise ValueError("Final offline cache probe failed")
    return report


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--role",action="append",choices=tuple(ALLOWANCE))
    p.add_argument("--cache-dir",type=Path,required=True)
    p.add_argument("--install-missing",action="store_true")
    p.add_argument("--accept-model-terms",action="store_true")
    p.add_argument("--local-idle-confirmed",action="store_true")
    a=p.parse_args()
    roles=a.role or list(ALLOWANCE)
    if len(set(roles))!=len(roles):
        p.error("Duplicate role")
    if a.install_missing and not (a.accept_model_terms and a.local_idle_confirmed):
        p.error("Explicit model terms and idle confirmation required")
    try:
        from huggingface_hub import snapshot_download
        from huggingface_hub.utils import LocalEntryNotFoundError
        pins=anubis.load_pins()
        cache=a.cache_dir.expanduser().resolve(strict=True)
        if not cache.is_dir():
            raise ValueError("Specify existing actual Hugging Face hub cache")
        def snapshot(rec,offline):
            try:
                return snapshot_download(rec["repo"],revision=rec["revision"],
                    cache_dir=str(cache),local_files_only=offline)
            except LocalEntryNotFoundError:
                if offline:
                    return None
                raise
        report=(provision(pins,roles,snapshot,lambda:shutil.disk_usage(cache).free)
                if a.install_missing else inspect(pins,roles,snapshot))
        print(json.dumps({"models":report,"production_enabled":False,
            "note":"Essential-file probe only; auxiliary files, dependency environment and offline inference still need validation."},indent=2))
    except (OSError,ValueError,KeyError,TypeError,ImportError,RuntimeError) as e:
        p.exit(2,"Voice bootstrap stopped: "+str(e)+"\n")


if __name__=="__main__":
    main()
