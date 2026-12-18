#!/usr/bin/env python3
"""Dependency-free structure and resource-reference preflight."""
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parent.parent
required = ["project.godot", "scenes/main.tscn", "scripts/world.gd",
            "scripts/player.gd", "scripts/car.gd", "scripts/minimap.gd", "README.md"]
errors = []
for name in required:
    if not (root / name).is_file():
        errors.append(f"Missing file: {name}")
for path in root.rglob("*.gd"):
    data = path.read_text(encoding="utf8")
    for ref in re.findall(r'res://([^"\']+)', data):
        # This optional local bank is intentionally absent from public checkouts.
        # Only the directory constant is exempt; every static asset ref still fails.
        if path.relative_to(root).as_posix() == "scripts/character_bank.gd" and ref == "assets/creator_character_bank/":
            continue
        # The campus validator consumes a generated manifest in an isolated bake project.
        # The actual import/validator workflow verifies its existence and contents.
        if path.relative_to(root).as_posix() == "tools/lighting/validate_synaxis_campus.gd" and ref == "inputs.json":
            continue
        # The Assembly export stages one raw JSON file from the canonical
        # source. Require both the exact copy and its preset inclusion.
        if path.relative_to(root).as_posix() == "scripts/cascadia_graph.gd" and ref == "cascadia_region.json":
            source = root / "tools/asset_refinement/regional_concept.json"
            runner = (root / "tools/qa/cascadia.ps1").read_text(encoding="utf8")
            presets = (root / "export_presets.cfg").read_text(encoding="utf8")
            assembly = next((p for p in re.split(r"(?m)^\[preset\.\d+\]$", presets)
                             if 'name="Cascadia Assembly"' in p), "")
            include = re.search(r'(?m)^include_filter="([^"]*)"$', assembly)
            if not (source.is_file()
                    and "Copy-Item tools/asset_refinement/regional_concept.json cascadia_region.json" in runner
                    and include and ref in include.group(1).split(",")):
                errors.append("Missing canonical source, staging, or raw export filter for Cascadia atlas")
            continue
        if not (root / ref).exists():
            errors.append(f"Broken resource in {path.relative_to(root)}: {ref}")
    if re.search(r"^const\s+\w+\s*:=", data, flags=re.M):
        errors.append(f"Possible invalid GDScript const inference in {path}")
scene = root / "scenes/main.tscn"
if scene.exists() and 'res://scripts/world.gd' not in scene.read_text():
    errors.append("Main scene is not linked to world.gd")
if errors:
    print("Preflight failed:")
    for error in errors:
        print(f"  - {error}")
    sys.exit(1)
print("Project preflight passed (use Godot to validate GDScript).")
