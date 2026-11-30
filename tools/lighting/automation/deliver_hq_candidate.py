"""Deliver a selected, validated HQ scene with its matched atlas and dependencies.

A review project, not a production asset install. No Git publication or bake.
"""
import argparse
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess

from run_hq_campaign import ROOT, checked, evidence, load, save, sha

VALIDATORS = {
    "synaxis-campus": "tools/lighting/validate_synaxis_campus.gd",
    "synaxis-workfloor": "tools/lighting/validate_synaxis_workfloor.gd",
}
MARKERS = {
    "synaxis-campus": "CAMPUS_BAKE_INPUT PASS",
    "synaxis-workfloor": "WORKFLOOR_INPUT PASS",
}

def relative_name(value):
    # The older Windows stager wrote Windows separators in dependency keys.
    value = str(value).replace("\\", "/")
    parts = PurePosixPath(value)
    if not value or parts.is_absolute() or ":" in value or ".." in parts.parts or str(parts) != value:
        raise ValueError("Unsafe delivery path: " + value)
    return value

def selection(campaign, job_id, revision):
    campaign = campaign.resolve()
    ledger = load(checked(campaign, "campaign.json"))
    if ledger["schema"] != 2 or ledger["pins"]["revision"] != revision:
        raise ValueError("Campaign revision/schema differs")
    jobs = [j for j in ledger["jobs"] if j["id"] == job_id]
    if len(jobs) != 1 or jobs[0]["status"] != "validated-candidate":
        raise ValueError("Choose exactly one validated candidate")
    job = jobs[0]
    attempt = job["attempts"][-1]
    if not re.fullmatch(re.escape(job_id) + r"-[0-9a-f]{32}", attempt):
        raise ValueError("Invalid selected attempt")
    project = campaign / attempt
    if project.is_symlink() or project.resolve().parent != campaign:
        raise ValueError("Invalid attempt directory")
    checked(campaign, relative_name(job["archive"]), job["archive_sha256"])
    checked(project, "inputs.json", job["inputs_sha256"])
    evidence(project, "validated-candidate")
    inputs = load(checked(project, "inputs.json"))
    if (job["floor"] == 0 and (inputs["profile"] != "synaxis-campus" or inputs["experiment"] != job_id)
        or job["floor"] != 0 and (inputs["profile"] != "synaxis-workfloor" or inputs["level"] != job["floor"])):
        raise ValueError("Job and selected receiver scene differ")
    return project, job, ledger["pins"]

def inventory(project):
    inputs = load(checked(project, "inputs.json"))
    valid = load(checked(project, "validated-bake.json"))
    profile = inputs["profile"]
    if profile not in VALIDATORS:
        raise ValueError("Unknown receiver profile")
    # Godot can rewrite importer metadata after scanning. Raw texture/model
    # and scene inputs must match their original staged hashes; retain the
    # current importer presets and independently reimport in the destination.
    files = {}
    mutable_imports = []
    def add(name, expected=None):
        name = relative_name(name)
        path = checked(project, name, expected)
        digest = sha(path)
        if name in files and files[name] != digest:
            raise ValueError("Conflicting dependency " + name)
        files[name] = digest
    for key, digest in inputs["dependencies"].items():
        name = relative_name(key)
        if name.startswith("addons/"):
            continue  # No editor bake plugin is delivered or enabled.
        if not name.startswith(("assets/", "scenes/synaxis/", "tools/lighting/")) and name not in ("receiver_inventory.json", "furnishings_inventory.json", "campus_layout.json"):
            raise ValueError("Unclassified dependency " + name)
        if name.endswith(".import"):
            add(name)
            if files[name] != digest:
                mutable_imports.append(name)
        else:
            add(name, digest)
    scene = PurePosixPath(relative_name(inputs["scene"]))
    outputs = {}
    for entry in valid["outputs"]:
        name = relative_name(entry["file"])
        if PurePosixPath(name).name != name or PurePosixPath(name).suffix not in (".tscn", ".exr", ".lmbake"):
            raise ValueError("Unrecognized baked output")
        if name in outputs:
            raise ValueError("Duplicate baked output")
        path = str(scene.parent / name)
        add(path, entry["sha256"])
        if (project / path).stat().st_size != entry["bytes"]:
            raise ValueError("Baked output size changed")
        outputs[name] = entry["sha256"]
        if (project / (path + ".import")).is_file():
            add(path + ".import")
    if scene.name not in outputs or not any(n.endswith(".exr") for n in outputs) or not any(n.endswith(".lmbake") for n in outputs):
        raise ValueError("Incomplete matched hierarchy")
    for name in ("inputs.json", "validated-bake.json", "bake-result.json"):
        add(name)
    if VALIDATORS[profile] not in files:
        raise ValueError("Missing original validator")
    return files, sorted(mutable_imports), inputs

def execute(godot, out, profile):
    # No GPU bake, no editor plugin. Validate imported actual mesh assignments.
    for name, args in [
        ("import", ["--headless", "--editor", "--path", str(out), "--import"]),
        ("validate", ["--headless", "--path", str(out), "--script", "res://" + VALIDATORS[profile], "--", "--baked"]),
    ]:
        log = out / (name + ".log")
        with log.open("w", encoding="utf-8") as stream:
            subprocess.run([str(godot), *args], stdout=stream, stderr=subprocess.STDOUT, check=True, timeout=900)
        body = log.read_text(encoding="utf-8", errors="replace")
        if re.search(r"SCRIPT ERROR:|Parse Error:|ERROR:", body) or (name == "validate" and MARKERS[profile] not in body):
            raise ValueError("Fresh-project " + name + " failed; preserve logs")

def deliver(campaign, job_id, revision, godot, out):
    campaign, out, godot = campaign.resolve(), out.resolve(), godot.resolve()
    if out.exists() or any(out == p or p in out.parents or out in p.parents for p in (ROOT, campaign)):
        raise ValueError("Use fresh destination outside checkout and campaign")
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Full reviewed Git revision required")
    actual = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    if actual != revision:
        raise ValueError("Checkout differs from campaign")
    subprocess.run(["git", "-C", str(ROOT), "diff", "--quiet", "HEAD", "--", "scripts", "scenes", "assets", "tools/lighting"], check=True)
    project, job, pins = selection(campaign, job_id, revision)
    if sha(godot) != pins["godot_sha256"]:
        raise ValueError("Engine differs from campaign")
    files, mutable, inputs = inventory(project)
    out.mkdir(parents=True)
    for name, digest in files.items():
        dest = out / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(checked(project, name, digest), dest)
        checked(out, name, digest)
    # Deliberately do not copy the original project file or bake plugin.
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="NightGrid Matched Candidate Review"\n[editor_plugins]\nenabled=PackedStringArray()\n[rendering]\nrenderer/rendering_method="forward_plus"\n', encoding="utf-8")
    execute(godot, out, inputs["profile"])
    for name, digest in files.items():
        if not name.endswith(".import"):
            checked(out, name, digest)
    report = {
        "status": "matched-review-only",
        "revision": revision, "job": job_id, "floor": job["floor"],
        "profile": inputs["profile"], "scene": inputs["scene"],
        "receivers": inputs["receivers"], "probes": inputs["probes"],
        "source_archive_sha256": job["archive_sha256"],
        "source_inputs_sha256": job["inputs_sha256"],
        "engine_sha256": pins["godot_sha256"],
        "regenerated_import_metadata": mutable,
        "files": {name: sha(checked(out, name)) for name in files},
        "project_sha256": sha(out/"project.godot"),
        "fresh_validation_log_sha256": sha(out/"validate.log"),
        "runtime_promotion": "not-approved",
    }
    save(out/"delivery.json", report)
    print("HQ_MATCHED_DELIVERY PASS", job_id, inputs["receivers"], "receivers", out)
    return report

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--campaign", type=Path, required=True)
    p.add_argument("--job", required=True)
    p.add_argument("--revision", required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    a = p.parse_args()
    deliver(a.campaign, a.job, a.revision, a.godot, a.out)
