"""Standalone native Ollama pilot with explicit external local candidate storage."""
import argparse
from contextlib import contextmanager
import json
import os
from pathlib import Path
import shutil
import urllib.request

import local_llm_pilot as pilot

REPO=Path(__file__).resolve().parents[2]
GIB=1024**3


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise ValueError("Unexpected Ollama redirect")


def api(path,payload=None):
    if path not in ("/api/tags","/api/ps","/api/generate"):
        raise ValueError("Unsupported local endpoint")
    if (path=="/api/generate") != (payload is not None):
        raise ValueError("Invalid request")
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    req=urllib.request.Request("http://127.0.0.1:11434"+path,
        data=pilot.canonical(payload) if payload is not None else None,
        headers={"Content-Type":"application/json"})
    with opener.open(req,timeout=300 if payload is not None else 10) as response:
        raw=response.read(1048576+1)
    if len(raw)>1048576:
        raise ValueError("Oversized Ollama response")
    result=json.loads(raw,object_pairs_hook=pilot.unique)
    if not isinstance(result,dict) or result.get("error"):
        raise ValueError("Invalid Ollama response")
    return result


def storage(path,repo=REPO,usage=shutil.disk_usage):
    root=Path(os.path.abspath(os.path.expanduser(str(path))))
    if root.resolve(strict=True)!=root or not root.is_dir():
        raise ValueError("Use an existing, non-symlink local output directory")
    if root==repo or repo in root.parents:
        raise ValueError("Candidate output must be outside the game checkout")
    # This portable lane does not replace Anubis's NAS/WSL recovery contract.
    mount=Path("/mnt/z")
    if os.name!="nt" and (root==mount or mount in root.parents):
        raise ValueError("Use the guarded Anubis NAS launcher for /mnt/z")
    identity=root.stat()
    def check():
        if root.resolve(strict=True)!=root or not root.is_dir():
            raise ValueError("Output directory changed")
        now=root.stat()
        if (now.st_dev,now.st_ino)!=(identity.st_dev,identity.st_ino):
            raise ValueError("Output volume or directory changed")
        parent=root/"Gen2"/"llm-pilots"
        if parent.resolve()!=parent:
            raise ValueError("Output path redirected")
        if usage(root).free<25*GIB:
            raise ValueError("Local output volume reserve below 25 GiB")
    check()
    return root,check


@contextmanager
def lease(lock):
    # Per-user advisory lease across portable launches, not an Ollama-wide
    # scheduler. A crash leaves a fail-closed stale marker for inspection.
    fd=os.open(lock,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
    try:
        with os.fdopen(fd,"w") as handle:
            handle.write(str(os.getpid())+"\n")
        yield
    finally:
        lock.unlink()


def launch(names,batch,out,call=api,lock=None):
    root,check=storage(out)
    with lease(lock or Path.home()/".nightgrid-portable-llm.lock"):
        return pilot.run(call,names,batch,root=root,check=check)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    mode=p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--list",action="store_true")
    mode.add_argument("--execute",action="store_true")
    p.add_argument("--output-root",type=Path)
    p.add_argument("--model",action="append",default=[])
    p.add_argument("--batch",default="llm-pilot-001")
    p.add_argument("--local-idle-confirmed",action="store_true")
    a=p.parse_args()
    try:
        if a.list:
            print(json.dumps(pilot.inventory(api),indent=2))
        else:
            if not a.local_idle_confirmed or a.output_root is None:
                p.error("Confirm local-only idle inference and specify an existing external output root")
            print("LLM_PILOT PASS: candidate-only",launch(a.model,a.batch,a.output_root))
    except (OSError,ValueError,KeyError,TypeError,RuntimeError) as e:
        p.exit(2,"Portable LLM pilot stopped: "+str(e)+"\n")


if __name__=="__main__":
    main()
