"""Read-only audit of Night 3 work orders; deliberately cannot launch jobs."""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
REGISTER = ROOT / "tools/asset_refinement/hq_night3_work_orders.json"

def validate(data, tracked):
    if data.get("schema") != 1 or data.get("status") != "planning-only":
        raise ValueError("Not a planning register")
    jobs = data["jobs"]
    states = {"existing-evidence", "implementation-pending", "survey-pending", "review-pending"}
    if not jobs or len({row["id"] for row in jobs}) != len(jobs):
        raise ValueError("Missing or duplicate job IDs")
    seen = set()
    for row in jobs:
        if row["state"] not in states or not row["outputs"] or not row["gate"]:
            raise ValueError("Unreviewed work order contract: " + row["id"])
        if not set(row["depends"]) <= seen:
            raise ValueError("Unknown, cyclic or unordered dependency: " + row["id"])
        if not row["sources"] or not set(row["sources"]) <= tracked:
            raise ValueError("Unknown tracked source: " + row["id"])
        seen.add(row["id"])
    if data["limits"]["concurrent_gpu_jobs"] != 1:
        raise ValueError("One GPU job at a time")
    return jobs

def main():
    data = json.loads(REGISTER.read_text(encoding="utf-8"))
    tracked = set(subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True).splitlines())
    jobs = validate(data, tracked)
    print("NIGHT 3 PLANNING AUDIT — NOT DISPATCH READY")
    for row in jobs:
        print(row["id"], row["lane"], row["state"], sep=" | ")
    print("Work orders:", len(jobs), "; executable jobs authorized: 0")

if __name__ == "__main__":
    main()
