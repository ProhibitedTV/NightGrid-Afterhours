"""Prepare one new isolated workfloor project from the actual authored recipe."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
from prepare_pilot import ROOT

SCENE = "scenes/synaxis/workfloor.tscn"
EXPORT = "tools/lighting/export_synaxis_workfloor_bake.gd"
VALIDATE = "tools/lighting/validate_synaxis_workfloor.gd"
CAPTURE = "tools/lighting/capture_synaxis_workfloor.gd"

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def stage(out, godot, level):
    out = out.resolve()
    if out.exists() or out == ROOT or ROOT in out.parents or out in ROOT.parents:
        raise ValueError("Use a fresh isolated directory outside checkout")
    if level not in (-1,1,2,3,4,13):
        raise ValueError("Only authored HQ floors -1, 1–4 and 13")
    version = subprocess.check_output([str(godot), "--version"], text=True).strip()
    # This stage only exports and reloads unbaked geometry. Preserve the
    # separate 4.7.2 native lightmap campaign and its evidence acceptance.
    if not re.fullmatch(r"(?:4\.7\.2|4\.8)\.stable\.official\.[0-9a-f]{9,40}", version):
        raise ValueError("Require official Godot 4.7.2 or 4.8 stable: " + version)
    out.mkdir(parents=True)
    log_path=out/"stage.stdout.log"
    with log_path.open("w", encoding="utf-8") as log:
        try:
            subprocess.run([str(godot),"--headless","--path",str(ROOT),"--check-only","--script","res://"+EXPORT],
                           stdout=log,stderr=subprocess.STDOUT,check=True,timeout=90)
            subprocess.run([str(godot),"--headless","--path",str(ROOT),"--script","res://"+EXPORT,
                            "--",str(level),str(out)],stdout=log,stderr=subprocess.STDOUT,
                           check=True,timeout=900)
        except (subprocess.TimeoutExpired,subprocess.CalledProcessError):
            log.flush()
            print(log_path.read_text(encoding="utf-8",errors="replace")[-16000:],flush=True)
            raise
    body=log_path.read_text(encoding="utf-8",errors="replace")
    if "WORKFLOOR_STAGE PASS" not in body or re.search(r"SCRIPT ERROR:|Parse Error:|ERROR:",body):
        print(body[-16000:],flush=True)
        raise ValueError("Missing clean stage acceptance marker")
    inv = json.loads((out/"receiver_inventory.json").read_text(encoding="utf-8"))
    if inv["level"] != level or not inv["receivers"] or len(inv["probes"]) != 4:
        raise ValueError("Unexpected floor inventory")
    scene = out/SCENE
    scene.parent.mkdir(parents=True)
    (out/"workfloor.tscn").rename(scene)
    # Scene contains baked-in geometry and real material resources. Copy only
    # direct source dependencies; reject unknown paths and stale import UIDs.
    source = scene.read_text(encoding="utf-8")
    hashes = {}
    def copy(relative):
        src = ROOT/relative
        if not src.is_file() or ROOT not in src.resolve().parents:
            raise ValueError("Missing/unsafe dependency "+relative)
        dst = out/relative
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src,dst)
        hashes[relative] = sha(dst)
    for relative in sorted(set(re.findall(r'path="res://([^"]+)"',source))):
        if not relative.startswith("assets/") or "::" in relative:
            raise ValueError("Unclassified scene dependency "+relative)
        copy(relative)
        if (ROOT/(relative+".import")).is_file():
            copy(relative+".import")
    # Remove source UIDs only from external records, preserve paths.
    source=re.sub(r'^(\[ext_resource[^\n]*?) uid="[^"]+"',r'\1',source,flags=re.M)
    scene.write_text(source,encoding="utf-8")
    for relative in (VALIDATE,CAPTURE):
        copy(relative)
    plugin=out/"addons/nightgrid_bake"
    plugin.mkdir(parents=True)
    shutil.copy2(Path(__file__).with_name("pilot_plugin.gd.txt"),plugin/"pilot_plugin.gd")
    (plugin/"plugin.cfg").write_text('[plugin]\nname="NightGrid Bake Pilot"\ndescription="Isolated editor lightmap automation"\nauthor="BitRiver"\nversion="1.0"\nscript="pilot_plugin.gd"\n',encoding="utf-8")
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="NightGrid Isolated Workfloor"\n[editor_plugins]\nenabled=PackedStringArray("res://addons/nightgrid_bake/plugin.cfg")\n[rendering]\nrenderer/rendering_method="forward_plus"\n',encoding="utf-8")
    hashes["receiver_inventory.json"]=sha(out/"receiver_inventory.json")
    hashes["addons/nightgrid_bake/pilot_plugin.gd"]=sha(plugin/"pilot_plugin.gd")
    (out/"inputs.json").write_text(json.dumps({
        "profile":"synaxis-workfloor","scene":SCENE,"gi_node":"Indirect","level":level,
        "receivers":len(inv["receivers"]),"probes":len(inv["probes"]),
        "experiment":"workfloor-static","unbaked_scene_sha256":sha(scene),
        "dependencies":hashes,"source_hashes":inv["source_hashes"],
        "scope":inv["scope"]
    },indent=2)+"\n",encoding="utf-8")
    (out/"nightgrid_bake_pilot.marker").write_text("isolated workfloor candidate\n",encoding="utf-8")
    print("WORKFLOOR_INPUTS STAGED",out)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--godot",type=Path,required=True)
    p.add_argument("--level",type=int,required=True)
    a=p.parse_args()
    stage(a.out,a.godot,a.level)
