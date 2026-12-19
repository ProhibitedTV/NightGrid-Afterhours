"""Stage the actual runtime furniture scene in an isolated campus bake."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

SCENE="scenes/synaxis/campus_furnishings.tscn"
EXPORT="tools/lighting/export_synaxis_campus_furnishings.gd"

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def stage_furnishings(root,out,source,hashes,godot):
    if godot is None:
        raise ValueError("Furnished trial requires --godot and imported checkout")
    version=subprocess.check_output([str(godot),"--version"],text=True)
    if not re.match(r"^4\.8(?:\.0)?\.stable(?:[.\-+]|$)",version):
        raise ValueError("Require Godot 4.8.0")
    log=out/"furnishings-export.log"
    # Fail early instead of allowing an unimported project to enter an
    # unbounded script parse error loop. CI imports before calling us.
    if not (root/".godot"/"imported").is_dir():
        raise ValueError("Import the existing checkout before furnishing export")
    with log.open("w",encoding="utf-8") as stream:
        try:
            subprocess.run([str(godot),"--headless","--path",str(root),"--check-only","--script","res://"+EXPORT],
                           stdout=stream,stderr=subprocess.STDOUT,check=True,timeout=90)
            subprocess.run([str(godot),"--headless","--path",str(root),"--script","res://"+EXPORT,
                            "--",str(out)],stdout=stream,stderr=subprocess.STDOUT,check=True,timeout=300)
        except (subprocess.TimeoutExpired,subprocess.CalledProcessError):
            stream.flush()
            print(log.read_text(encoding="utf-8",errors="replace")[-12000:])
            raise
    output=log.read_text(encoding="utf-8",errors="replace")
    if "CAMPUS_FURNISHINGS PASS" not in output or re.search(r"SCRIPT ERROR:|Parse Error:|ERROR:",output):
        raise ValueError("Furniture export failed; inspect log")
    inventory=out/"furnishings_inventory.json"
    report=json.loads(inventory.read_text(encoding="utf-8"))
    if report["status"]!="unbaked-candidate" or report["source_sha256"]!=digest(root/"scripts/synaxis_campus_furnishings.gd") or report["core_source_sha256"]!=digest(root/"scripts/synaxis_office_finish.gd") or report["reception_source_sha256"]!=digest(root/"scripts/synaxis_office.gd") or report["reception_count"]<18 or len(report["receivers"])<40:
        raise ValueError("Unexpected furnished receiver inventory")
    scene=out/SCENE
    (out/"campus_furnishings.tscn").rename(scene)
    text=scene.read_text(encoding="utf-8")
    for relative in sorted(set(re.findall(r'path="res://([^"]+)"',text))):
        src=root/relative
        if not relative.startswith("assets/") or "::" in relative or not src.is_file() or root not in src.resolve().parents:
            raise ValueError("Unclassified furniture dependency "+relative)
        for rel in (relative,relative+".import"):
            original=root/rel
            if not original.is_file():
                continue
            target=out/rel
            target.parent.mkdir(parents=True,exist_ok=True)
            if target.exists():
                if digest(target)!=digest(original) and not rel.endswith(".import"):
                    raise ValueError("Conflicting texture dependency "+rel)
            else:
                shutil.copy2(original,target)
            hashes[rel]=digest(target)
    text=re.sub(r'^(\[ext_resource[^\n]*?) uid="[^"]+"',r'\1',text,flags=re.M)
    scene.write_text(text,encoding="utf-8")
    hashes[SCENE]=digest(scene)
    hashes["furnishings_inventory.json"]=digest(inventory)
    i=source.index("[sub_resource")
    source=source[:i]+f'[ext_resource type="PackedScene" path="res://{SCENE}" id="CampusFurniture"]\n\n'+source[i:]
    i=source.index('[node name="Indirect"')
    source=source[:i]+'[node name="CampusFurnitureFitout" parent="." instance=ExtResource("CampusFurniture")]\n\n'+source[i:]
    return source,report["receivers"]
