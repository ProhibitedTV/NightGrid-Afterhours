"""Read-only review of the source-bound Night 1 interruption. Never dispatch."""
import argparse
import hashlib
import json
from pathlib import Path

SOURCE = "075b4ee59d87efa6edfb6b28ef4b06462975c31e"
STAGES = ("music", "layouts", "street_plan", "regional_plan", "buildings",
          "district_buildings", "botanical", "environments", "decals", "characters",
          "impostors", "reception", "synaxis-ground", "visual", "visual_detail",
          "inventory", "review_packet", "review_detail", "evidence", "dashboard")


def read_regular(path):
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"Missing or linked evidence {path.name}")
    return path.read_bytes()


def review(run, expected_digest):
    if run.is_symlink() or run.name != "cascadia-night1":
        raise ValueError("Expected the original cascadia-night1 directory")
    ledger = run / "production.json"
    original = read_regular(ledger)
    if hashlib.sha256(original).hexdigest() != expected_digest:
        raise ValueError("Ledger changed since independent review")
    state = json.loads(original)
    sig = state["signature"]
    if (state["schema"] != 1 or sig["source"] != SOURCE or sig["stages"] != list(STAGES)
            or sig["visual_mode"] not in ("existing", "full") or set(state["entries"]) != set(STAGES)):
        raise ValueError("Unexpected source or stage plan")
    hashes = {}
    for i, name in enumerate(STAGES):
        entry = state["entries"][name]
        expected = "completed" if i < 12 else "failed" if i == 12 else "pending"
        if entry["status"] != expected:
            raise ValueError(f"Unexpected checkpoint {name}")
        if expected == "pending":
            if entry["attempts"] != 0:
                raise ValueError(f"Already attempted {name}")
            continue
        attempt = entry["attempts"]
        code = entry["exit_code"]
        if (type(attempt) is not int or attempt < 1 or type(code) is not int
                or (code == 0) != (expected == "completed")
                or entry["log"] != f"{name}-{attempt}.log"):
            raise ValueError(f"Invalid attempt or log for {name}")
        hashes[entry["log"]] = hashlib.sha256(read_regular(run / entry["log"])).hexdigest()
    if read_regular(ledger) != original:
        raise ValueError("Ledger changed during review")
    return {"schema": 1, "source": SOURCE, "ledger_sha256": expected_digest,
            "logs": hashes, "status": "partial", "approval": "review-required",
            "failed": "synaxis-ground", "visual_mode": sig["visual_mode"],
            "linux_godot_path": sig["linux_godot_path"],
            "independent_catalogs": [
                {"stage": "visual", "batch": "visual-001", "catalog": "default"},
                {"stage": "visual_detail", "batch": "visual-coastal-detail-001",
                 "catalog": "tools/visual_studio/catalog_coastal_detail.json"}]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    parser.add_argument("--ledger-sha256", required=True)
    args = parser.parse_args()
    print(json.dumps(review(args.run, args.ledger_sha256), indent=2, sort_keys=True))
