"""Explicit sequential local batch queue. No daemon, automatic approval or publication."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from factory_ledger import atomic, now, RUN_ID, STAGES

BATCH = re.compile(r"visual-[a-z0-9][a-z0-9-]{0,40}")
QUEUE = re.compile(r"[a-z0-9][a-z0-9-]{0,40}")


def plan(path):
    data=json.loads(path.read_text(encoding="utf-8"))
    if data["schema"]!=1 or not QUEUE.fullmatch(data["id"]):
        raise ValueError("Invalid queue identity")
    rows=data["batches"]
    if not isinstance(rows,list) or not 1<=len(rows)<=100:
        raise ValueError("Queue must contain 1..100 batches")
    seen=set()
    result=[]
    for row in rows:
        batch=row["batch"]
        mode=row.get("mode","full")
        if not BATCH.fullmatch(batch) or batch in seen or mode not in ("full","existing","smoke"):
            raise ValueError("Invalid or duplicate batch")
        seen.add(batch)
        catalog=row.get("catalog")
        if batch!="visual-001" and not catalog:
            raise ValueError("Custom batch requires catalog")
        if batch=="visual-001" and catalog:
            raise ValueError("Original batch uses built-in catalog")
        if catalog:
            cat=(path.parent/catalog).resolve()
            if not cat.is_file():
                raise ValueError("Catalog missing")
            raw=cat.read_bytes()
            if json.loads(raw)["batch"]!=batch:
                raise ValueError("Catalog batch mismatch")
            catalog=str(cat)
            digest=hashlib.sha256(raw).hexdigest()
        else:
            digest=None
        result.append({"batch":batch,"mode":mode,"catalog":catalog,"catalog_sha256":digest})
    return data["id"],result


def factory_root(root,batch):
    # Match run_factory.sh: original visual-001 predates per-batch directories.
    runs=root.parent/"FactoryRuns"
    return runs if batch=="visual-001" else runs/batch


def previous_run(root,batch):
    """Optional telemetry boundary; never prevent dispatch on an unreadable pointer."""
    try:
        pointer=factory_root(root,batch)/"latest.json"
        if not pointer.exists():
            return None
        ident=json.loads(pointer.read_text(encoding="utf-8"))["id"]
        if isinstance(ident,str) and RUN_ID.fullmatch(ident):
            return ident
    except (OSError,ValueError,KeyError,TypeError):
        pass
    return "unknown"


def run(path,root,launcher,invoke=subprocess.run):
    ident,rows=plan(path)
    root.mkdir(parents=True,exist_ok=True)
    with (root/".queue.lock").open("a") as lock:
        fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        state_path=root/(ident+".json")
        if state_path.exists():
            state=json.loads(state_path.read_text())
            if state["plan"]!=rows:
                raise ValueError("Queue plan changed; choose a new queue ID")
        else:
            state={"schema":1,"id":ident,"plan":rows,"created":now(),
                   "entries":{r["batch"]:{"status":"pending","attempts":0} for r in rows}}
        for row in rows:
            batch=row["batch"]
            entry=state["entries"][batch]
            if entry["status"]=="completed":
                continue
            if row["catalog"] and hashlib.sha256(Path(row["catalog"]).read_bytes()).hexdigest()!=row["catalog_sha256"]:
                raise ValueError("Catalog changed after queue planning")
            # All custom outputs are determined by the factory, not supplied shell commands.
            env=dict(os.environ,ANUBIS_BATCH=batch,ANUBIS_SKIP_AUDIO="1")
            env.pop("ANUBIS_VISUAL_CATALOG",None)
            if row["catalog"]:
                env["ANUBIS_VISUAL_CATALOG"]=row["catalog"]
            # A retry has no terminal outcome until this invocation returns.
            entry.pop("finished",None)
            entry.pop("exit_code",None)
            entry.update(status="running",started=now(),attempts=entry["attempts"]+1,
                         previous_factory_run=previous_run(root,batch))
            atomic(state_path,state)
            print("Queue batch:",batch,flush=True)
            try:
                rc=invoke(["bash",str(launcher),row["mode"]],env=env).returncode
            except KeyboardInterrupt:
                entry.update(status="interrupted",finished=now(),exit_code=130)
                atomic(state_path,state)
                return 130
            entry.update(status="completed" if rc==0 else "failed",finished=now(),exit_code=rc)
            atomic(state_path,state)
            if rc:
                print("Queue paused at",batch,"; rerun after correcting the failure.")
                return rc
        print("Queue processes completed; assets still require review.")
        return 0


def status(path,root):
    """Read atomic queue snapshots without taking the dispatch lock or writing files."""
    ident,rows=plan(path)
    state_path=root/(ident+".json")
    if not state_path.exists():
        return {"id":ident,"status":"not-started","completed":0,"total":len(rows),
                "entries":[{"batch":r["batch"],"status":"pending","attempts":0} for r in rows],
                "scope":"ledger snapshot; not asset approval"}
    state=json.loads(state_path.read_text(encoding="utf-8"))
    if state["schema"]!=1 or state["id"]!=ident or state["plan"]!=rows:
        raise ValueError("Queue ledger does not match the selected plan")
    if set(state["entries"])!={r["batch"] for r in rows}:
        raise ValueError("Queue ledger entries do not match the plan")
    entries=[]
    for row in rows:
        batch=row["batch"]
        entry=state["entries"][batch]
        if entry["status"] not in ("pending","running","completed","failed","interrupted"):
            raise ValueError("Invalid queue entry status")
        # Old dispatchers retained terminal fields from earlier attempts.
        # Keep compatibility with their live ledgers without reporting them
        # as the current attempt outcome.
        keys=("status","attempts","started")
        if entry["status"] in ("completed","failed","interrupted"):
            keys+=("finished","exit_code")
        item={"batch":batch,**{k:entry[k] for k in keys if k in entry}}
        if entry["status"]=="running":
            # The previous attempt's latest pointer can survive until the new
            # factory process starts. Never attribute its stages to this attempt.
            batch_root=factory_root(root,batch)
            latest=batch_root/"latest.json"
            if latest.is_file():
                run_id=json.loads(latest.read_text(encoding="utf-8"))["id"]
                if not RUN_ID.fullmatch(run_id):
                    raise ValueError("Invalid factory run identity")
                run_dir=batch_root/run_id
                if run_dir.is_symlink():
                    raise ValueError("Symlink run not allowed")
                factory=json.loads((run_dir/"run.json").read_text(encoding="utf-8"))
                if factory["id"]!=run_id:
                    raise ValueError("Factory run identity mismatch")
                # Second-resolution timestamps alone cannot distinguish two
                # attempts launched within one second. New dispatchers record
                # the previous pointer; legacy/unknown boundaries are conservative.
                previous=entry.get("previous_factory_run","unknown")
                fresh=(factory["started"]>entry["started"] if previous=="unknown" else
                       factory["started"]>=entry["started"] and run_id!=previous)
                if fresh and factory.get("mode")==row["mode"]:
                    item["factory_run"]=run_id
                    item["factory_status"]=factory["status"]
                    item["stages"]={name:factory["stages"][name]["status"]
                                    for name in STAGES if name in factory["stages"]}
        entries.append(item)
    completed=sum(e["status"]=="completed" for e in entries)
    overall=("completed" if completed==len(rows) else
             "running" if any(e["status"]=="running" for e in entries) else
             "paused" if any(e["status"] in ("failed","interrupted") for e in entries) else "pending")
    return {"id":ident,"status":overall,"completed":completed,"total":len(rows),"entries":entries,
            "scope":"ledger snapshot; running can be stale after interruption; legacy same-second stage attribution may be omitted; not asset approval"}


def main():
    p=argparse.ArgumentParser()
    p.add_argument("manifest",type=Path)
    p.add_argument("--root",type=Path,required=True)
    p.add_argument("--status",action="store_true",help="Read queue and current stage snapshots without starting work")
    a=p.parse_args()
    if a.status:
        print(json.dumps(status(a.manifest.resolve(),a.root.resolve()),indent=2))
        return 0
    return run(a.manifest.resolve(),a.root.resolve(),Path(__file__).with_name("run_factory.sh"))


if __name__=="__main__":
    sys.exit(main())
