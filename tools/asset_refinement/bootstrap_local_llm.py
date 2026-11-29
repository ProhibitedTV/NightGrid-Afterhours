"""Portable first-time local LLM provisioning. Read-only by default."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import urllib.request

MODELS = {"qwen2.5:7b": 5, "qwen3.5:9b": 8, "gemma4:12b": 10, "gemma4:26b-a4b": 22}
DEFAULT = ("qwen3.5:9b", "gemma4:12b")
GIB = 1024**3
URL = "http://127.0.0.1:11434"
# Conservative download/storage planning allowances, not measured requirements.


def api(path):
    if path not in ("/api/tags", "/api/ps"):
        raise ValueError("Unexpected API path")
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            raise ValueError("Unexpected Ollama redirect")
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())
    with opener.open(URL+path, timeout=10) as response:
        raw=response.read(1024*1024+1)
    if len(raw)>1024*1024:
        raise ValueError("Oversized Ollama inventory")
    return json.loads(raw)


def cached(call):
    rows=call("/api/tags")["models"]
    result={}
    for row in rows:
        name=row.get("name")
        if name not in MODELS:
            continue
        if name in result:
            raise ValueError("Duplicate model tag")
        sha=row.get("digest","")
        if (row.get("remote_host") or row.get("remote_model")
                or not re.fullmatch(r"(?:sha256:)?[0-9a-f]{64}",sha)):
            raise ValueError("Invalid or remote model identity: "+name)
        result[name]=sha
    return result


def plan(call, names):
    if not names or len(set(names))!=len(names) or any(n not in MODELS for n in names):
        raise ValueError("Choose distinct supported local tags")
    installed=cached(call)
    missing=[n for n in names if n not in installed]
    return {"selected":list(names), "cached":{n:installed[n] for n in names if n in installed},
            "missing":missing, "estimated_storage_allowance_gib":sum(MODELS[n] for n in missing),
            "reserve_gib":25, "production_enabled":False}


def provision(call, names, store, free, pull):
    before=plan(call,names)
    if not before["missing"]:
        return before
    if not store.is_dir():
        raise ValueError("Provide the actual existing Ollama server model-store directory")
    if call("/api/ps")["models"]:
        raise ValueError("Ollama has loaded models; stop and coordinate with other consumers")
    if free(store)<(25+before["estimated_storage_allowance_gib"])*GIB:
        raise ValueError("Insufficient space for missing models and 25 GiB reserve")
    for name in before["missing"]:
        if call("/api/ps")["models"]:
            raise ValueError("Ollama became busy")
        current=cached(call)
        if any(current.get(n)!=d for n,d in before["cached"].items()):
            raise ValueError("Existing selected model changed during setup")
        if name in current:
            continue
        if free(store)<(25+MODELS[name])*GIB:
            raise ValueError("Storage reserve would be breached")
        pull(name)
        current=cached(call)
        if name not in current or free(store)<25*GIB:
            raise ValueError("Download verification or reserve failed")
        before["cached"][name]=current[name]
    after=plan(call,names)
    if after["missing"] or any(after["cached"].get(n)!=d for n,d in before["cached"].items()):
        raise ValueError("Final model inventory mismatch")
    return after


def pull_model(name):
    exe=shutil.which("ollama")
    if not exe:
        raise RuntimeError("Install Ollama from https://ollama.com/download and start its local server first")
    env=dict(os.environ, OLLAMA_HOST=URL)
    subprocess.run([exe,"pull",name],env=env,check=True,timeout=7200)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--model",action="append",choices=MODELS)
    p.add_argument("--install-missing",action="store_true")
    p.add_argument("--model-store",type=Path)
    p.add_argument("--accept-model-terms",action="store_true")
    p.add_argument("--local-idle-confirmed",action="store_true")
    a=p.parse_args()
    names=a.model or DEFAULT
    try:
        if a.install_missing:
            if not (a.accept_model_terms and a.local_idle_confirmed and a.model_store):
                p.error("Installation requires explicit model terms, idle confirmation and actual server model-store path")
            report=provision(api,names,a.model_store,lambda p:shutil.disk_usage(p).free,pull_model)
        else:
            report=plan(api,names)
        print(json.dumps(report,indent=2))
    except (OSError,ValueError,RuntimeError,KeyError,TypeError,subprocess.SubprocessError) as e:
        p.exit(2,"Bootstrap stopped: "+str(e)+"\n")


if __name__=="__main__":
    main()
