"""Read-only local model inventory and candidate-only design comparison."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time

NAS = Path("/mnt/z/NightGrid-Afterhours/Visual")
ROLES = ("world_designer", "art_director", "narrative_writer", "quality_reviewer")
BRIEF = """Design a grounded small industrial alley in Morrow Bay (NightGrid: Afterhours),
a near-future coastal corporate-tech city. Respect existing Brickwater character,
realistic human scale, reusable materials and bounded Godot Forward+ render and
collision costs on RTX 3060 12GB. Four short original proposals: plausible layout,
art assets/materials, optional dialogue/encounter, and realism/performance review.
No DLC, real brands, copied IP, code, commands or changes to canonical story.
Each role needs a title and proposal. These are human-review candidates only."""
SCHEMA = {"type": "object", "required": list(ROLES), "additionalProperties": False,
          "properties": {r: {"type": "object", "required": ["title", "proposal"],
              "additionalProperties": False, "properties": {
              "title": {"type": "string", "minLength": 1, "maxLength": 100},
              "proposal": {"type": "string", "minLength": 1, "maxLength": 600}}}
              for r in ROLES}}
OPTIONS = {"num_ctx": 4096, "num_predict": 2048, "temperature": 0.4, "seed": 308}
THINKING_FAMILIES = frozenset(("qwen35", "qwen3", "gemma4"))
THINKING_POLICY = "disable-for-known-thinking-families-v1"


def canonical(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, allow_nan=False,
                      separators=(",", ":")).encode()


def digest(value):
    return hashlib.sha256(canonical(value)).hexdigest()


def unique(pairs):
    result = {}
    for k, v in pairs:
        if k in result:
            raise ValueError("Duplicate JSON key")
        result[k] = v
    return result


def api(path, payload=None):
    if path not in ("/api/tags", "/api/ps", "/api/generate"):
        raise ValueError("Unsupported local endpoint")
    # Reuse Windows Ollama. No daemon migration, LAN exposure, pull or install.
    timeout = 300 if payload is not None else 10
    cmd = ["/mnt/c/Windows/System32/curl.exe", "-q", "--noproxy", "*",
           "--fail", "--silent", "--show-error", "--max-time", str(timeout),
           "--max-filesize", "1048576"]
    if payload is not None:
        cmd += ["-H", "Content-Type: application/json", "--data-binary", "@-"]
    cmd += ["http://127.0.0.1:11434" + path]
    p = subprocess.run(cmd, input=None if payload is None else canonical(payload),
                       capture_output=True, timeout=timeout+5)
    if p.returncode or len(p.stdout) > 1048576:
        raise RuntimeError("Windows local Ollama request failed")
    data = json.loads(p.stdout, object_pairs_hook=unique)
    if not isinstance(data, dict) or data.get("error"):
        raise ValueError("Invalid Ollama response")
    return data


def inventory(call):
    result = {}
    for row in call("/api/tags")["models"]:
        name, sha = row.get("name"), row.get("digest")
        if (not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.:/-]{0,127}", name)
                or "cloud" in name.lower() or row.get("remote_host") or row.get("remote_model")
                or not isinstance(sha, str) or not re.fullmatch(r"(?:sha256:)?[0-9a-f]{64}", sha)):
            continue
        if name in result:
            raise ValueError("Ambiguous model name")
        result[name] = {"digest": sha, "size": row.get("size"), "details": row.get("details", {})}
    return result


def validate(raw):
    d = json.loads(raw, object_pairs_hook=unique)
    if not isinstance(d, dict) or set(d) != set(ROLES):
        raise ValueError("Expected four roles")
    for item in d.values():
        if not isinstance(item, dict) or set(item) != {"title", "proposal"}:
            raise ValueError("Unexpected proposal fields")
        for key, limit in (("title", 100), ("proposal", 600)):
            v = item[key]
            if not isinstance(v, str) or not v.strip() or len(v) > limit:
                raise ValueError("Invalid proposal text")
    return d


def guard():
    if not os.path.ismount("/mnt/z") or NAS.resolve() != NAS or not NAS.is_dir():
        raise RuntimeError("NAS unavailable; never use SSD fallback")
    if shutil.disk_usage(NAS).free < 10*1024**3 or shutil.disk_usage("/mnt/c").free < 25*1024**3:
        raise RuntimeError("Storage reserve breached")


def idle(call, attempts=1):
    for i in range(attempts):
        if call("/api/ps")["models"] == []:
            return
        if i+1 < attempts:
            time.sleep(1)
    raise RuntimeError("Ollama has loaded models; no further dispatch")


def run(call, names, batch, root=NAS, check=guard):
    if not re.fullmatch(r"llm-[a-z0-9][a-z0-9-]{0,35}", batch) or not 1 <= len(names) <= 4 or len(set(names)) != len(names):
        raise ValueError("Select 1–4 distinct installed model tags and a new llm-* batch")
    check()
    models = inventory(call)
    if any(n not in models for n in names):
        raise ValueError("Selected model unavailable locally")
    idle(call)
    parent = root/"Gen2"/"llm-pilots"
    if parent.resolve() != parent:
        raise ValueError("Unsafe pilot output path")
    out = parent/batch
    out.mkdir(parents=True, exist_ok=False)
    contract = {"schema": 1, "production_enabled": False, "brief": BRIEF,
                "thinking_policy": THINKING_POLICY,
                "format": SCHEMA, "options": OPTIONS, "models": {n: models[n] for n in names}}
    def record(filename, data):
        check()
        with (out/filename).open("x", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False, allow_nan=False)
            f.write("\n")
    record("contract.json", contract)
    for i, name in enumerate(names, 1):
        check()
        idle(call)
        if inventory(call).get(name, {}).get("digest") != models[name]["digest"]:
            raise ValueError("Model identity changed")
        payload = {"model": name, "prompt": BRIEF, "format": SCHEMA,
                   "options": OPTIONS, "stream": False, "keep_alive": 0}
        if models[name]["details"].get("family") in THINKING_FAMILIES:
            payload["think"] = False
        print("Generating:", name, "thinking:", payload.get("think", "model default"), flush=True)
        started = time.monotonic()
        result = call("/api/generate", payload)
        elapsed = time.monotonic()-started
        # Report bounded metadata, never raw reasoning or unvalidated model text.
        diagnostic = {"model":str(result.get("model"))[:128],
                      "done":result.get("done") is True,
                      "reason":str(result.get("done_reason"))[:80],
                      "eval_count":result.get("eval_count"),
                      "response_chars":len(result["response"]) if isinstance(result.get("response"),str) else None,
                      "thinking_chars":len(result["thinking"]) if isinstance(result.get("thinking"),str) else None,
                      "elapsed_seconds":round(elapsed,3)}
        print("Completion:", json.dumps(diagnostic), flush=True)
        if result.get("done") is not True or result.get("done_reason") != "stop" or result.get("model") != name:
            raise ValueError("Incomplete or unexpected model response; see completion metadata above")
        if inventory(call).get(name, {}).get("digest") != models[name]["digest"]:
            raise ValueError("Model identity changed")
        candidate = validate(result["response"])
        record("candidate-%02d.json"%i, {"model": name, "digest": models[name]["digest"],
               "contract_sha256": digest(contract), "candidate": candidate,
               "candidate_sha256": digest(candidate), "elapsed_seconds": round(elapsed, 3),
               "timing": {k: result.get(k) for k in ("total_duration", "load_duration",
                          "prompt_eval_count", "eval_count", "eval_duration")},
               "human_review": "pending", "production_enabled": False})
        idle(call, 10)
    record("complete.json", {"candidate_count": len(names), "contract_sha256": digest(contract),
                             "status": "candidate-only; human review pending"})
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__)
    m = p.add_mutually_exclusive_group(required=True)
    m.add_argument("--list", action="store_true")
    m.add_argument("--execute", action="store_true")
    p.add_argument("--model", action="append", default=[])
    p.add_argument("--batch", default="llm-pilot-001")
    p.add_argument("--local-idle-confirmed", action="store_true",
                   help="Operator confirms local-only model inference and no other Ollama consumers")
    a = p.parse_args()
    try:
        if a.list:
            print(json.dumps(inventory(api), indent=2))
        elif not a.local_idle_confirmed:
            p.error("Confirm local-only idle Ollama; do not interrupt Novel Generator")
        else:
            print("LLM_PILOT PASS: candidate-only", run(api, a.model, a.batch))
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as exc:
        p.exit(2, "LLM pilot stopped: "+str(exc)+"\n")


if __name__ == "__main__":
    main()
