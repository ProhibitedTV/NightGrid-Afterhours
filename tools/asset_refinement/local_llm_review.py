"""Read-only, digest-bound local design comparison packet. No LLM calls."""
import argparse
import json
import os
from pathlib import Path
import re
from local_llm_pilot import NAS, ROLES, BRIEF, SCHEMA, OPTIONS, THINKING_POLICY, LEGACY_BRIEF, LEGACY_SCHEMA, canonical, digest, unique, validate

MAX_BYTES = 1024 * 1024
RUBRIC = {
    "world_designer": ["plausible human scale and navigation", "district identity and concrete location use"],
    "art_director": ["specific original geometry/material briefs", "reusable assets and practical budgets"],
    "narrative_writer": ["distinctive voice and believable motivations", "fits canon and remains optional"],
    "quality_reviewer": ["actionable contradictions and fixes", "measurable performance/realism concerns"],
}


def read(path):
    if path.is_symlink() or not path.is_file() or path.stat().st_size > MAX_BYTES:
        raise ValueError("Missing or unsafe record: "+path.name)
    with path.open("rb") as f:
        raw = f.read(MAX_BYTES+1)
    if len(raw) > MAX_BYTES:
        raise ValueError("Oversized record")
    return json.loads(raw, object_pairs_hook=unique)


def verify(batch):
    if batch.is_symlink() or batch.resolve() != batch.absolute() or not batch.is_dir():
        raise ValueError("Unsafe or missing batch directory")
    contract = read(batch/"contract.json")
    version = contract["schema"]
    known = {1: (LEGACY_BRIEF, LEGACY_SCHEMA), 2: (BRIEF, SCHEMA)}
    if (type(version) is not int or version not in known or contract["production_enabled"] is not False
            or (contract["brief"], contract["format"]) != known[version]
            or contract["options"] != OPTIONS
            or ("thinking_policy" in contract and contract["thinking_policy"] != THINKING_POLICY)
            or (version == 2 and contract.get("thinking_policy") != THINKING_POLICY)):
        raise ValueError("Unknown comparison contract")
    models = contract["models"]
    if not isinstance(models, dict) or not 1 <= len(models) <= 4:
        raise ValueError("Invalid model count")
    for name, identity in models.items():
        if (not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.:/-]{0,127}", name)
                or not re.fullmatch(r"(?:sha256:)?[0-9a-f]{64}", identity["digest"])):
            raise ValueError("Invalid model identity")
    sha = digest(contract)
    complete = read(batch/"complete.json")
    if (complete["contract_sha256"] != sha or type(complete["candidate_count"]) is not int
            or complete["candidate_count"] != len(models)
            or complete["status"] != "candidate-only; human review pending"):
        raise ValueError("Incomplete or mismatched batch")
    expected = {"contract.json", "complete.json"} | {
        "candidate-%02d.json"%i for i in range(1, len(models)+1)}
    if {p.name for p in batch.iterdir()} != expected:
        raise ValueError("Unexpected batch contents")
    rows = []
    seen = set()
    for i in range(1, len(models)+1):
        row = read(batch/("candidate-%02d.json"%i))
        name = row["model"]
        if (name not in models or name in seen or row["digest"] != models[name]["digest"]
                or row["contract_sha256"] != sha or row["human_review"] != "pending"
                or row["production_enabled"] is not False):
            raise ValueError("Candidate identity mismatch")
        candidate = validate(canonical(row["candidate"]), substantive=version == 2)
        if row["candidate_sha256"] != digest(candidate):
            raise ValueError("Candidate hash mismatch")
        seen.add(name)
        rows.append({"model":name, "digest":row["digest"],
                     "elapsed_seconds":row["elapsed_seconds"], "timing":row["timing"],
                     "candidate":candidate})
    return {"schema":1, "contract_version":version, "contract_sha256":sha, "models":rows, "rubric":RUBRIC,
            "scores":None, "human_review":"pending", "production_enabled":False}


def markdown(report):
    # Model text is untrusted plain text. Fence length exceeds any embedded run.
    lines = ["# Local LLM design comparison", "", "Candidate-only. No model or asset approved.",
             "Contract: "+report["contract_sha256"], "",
             "Legacy structural-only validation; proposals may be headings." if report.get("contract_version") == 1 else "Minimum substance checks passed; human review still required.", ""]
    for role in ROLES:
        lines.extend(["## "+role.replace("_"," ").title(),"",
                      "Review: "+"; ".join(RUBRIC[role])+". Score each 1–5 after reading.",""])
        for i,row in enumerate(report["models"],1):
            p=row["candidate"][role]
            content=p["title"]+"\n"+p["proposal"]
            fence="`"*max(3,1+max((len(x) for x in re.findall(r"`+",content)),default=0))
            lines.extend(["### Candidate "+str(i)+" ("+row["model"]+")","",
                          fence+"text",content,fence,"","Score: ___ / 5; notes: ___",""])
    return "\n".join(lines)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--batch",default="llm-pilot-001")
    p.add_argument("--format",choices=("json","markdown"),default="markdown")
    a=p.parse_args()
    try:
        if not re.fullmatch(r"llm-[a-z0-9][a-z0-9-]{0,35}",a.batch):
            raise ValueError("Invalid batch")
        if not os.path.ismount("/mnt/z") or NAS.resolve()!=NAS:
            raise ValueError("NAS not mounted")
        report=verify(NAS/"Gen2"/"llm-pilots"/a.batch)
        print(json.dumps(report,indent=2,ensure_ascii=False) if a.format=="json" else markdown(report))
    except (OSError,ValueError,KeyError,TypeError) as e:
        p.exit(2,"Review blocked: "+str(e)+"\n")


if __name__=="__main__":
    main()
