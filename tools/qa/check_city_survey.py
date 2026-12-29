"""Validate the Morrow Bay survey and compare it to a live Godot export."""
import argparse
import hashlib
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT / "docs/world"
ATLAS = HERE / "atlas-v1.json"
CAPTURE = ROOT / "qa-output/city-survey.json"
SOURCES = ("world_plan", "north_slip_dock", "west_docks_service_frontage", "morrow_street_graph", "shop_row", "sidewalk_population",
           "walk_in_lot", "city_details", "brickwater_storefront", "rail_system",
           "venue_system", "civic_services", "starter_home", "starter_garage")
TABLES = ("blocks", "parcels", "streets", "walk_candidates", "stations")


def require(ok, label):
    if not ok:
        raise ValueError(label)


def point(v):
    return isinstance(v, list) and len(v) == 3 and all(
        type(n) in (int, float) and math.isfinite(n) and abs(n) <= 350 for n in v)


def xyz(v, expected):
    return point(v) and math.dist(v, expected) < .002


def provenance():
    return {name: hashlib.sha256((ROOT / "scripts" / (name + ".gd")).read_bytes()
            .replace(b"\r\n", b"\n")).hexdigest() for name in SOURCES}


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def check(doc):
    require(doc["schema"] == 1 and doc["revision"] == 2 and doc["layout"] == "morrow-bay",
            "Unexpected atlas revision")
    require(doc["sources"] == provenance(), "Source drift. Resurvey before changing a digest")
    families = load(HERE / "families-v1.json")
    require(families["schema"] == 1 and doc["sections"] == families["districts"], "Family schema")
    for policy in families["budgets"].values():
        near, far, slots, edge = policy
        require(all(type(x) is int and x > 0 for x in policy) and far < near and edge <= 4096,
                "Invalid proposed budget")
    blocks = {b["id"]: b for b in doc["blocks"]}
    require(len(blocks) == len(doc["blocks"]) == 64, "Missing or duplicate block")
    require(set(families["districts"]) == {b["district"] for b in blocks.values()}
            and len(families["districts"]) == 8, "District conflict")
    landmarks = [b["landmark"] for b in blocks.values() if b["landmark"]]
    require(len(set(landmarks)) == len(landmarks) == 8, "Landmark conflict")
    streets = {}
    for key, a, b in doc["streets"]:
        require(key not in streets and math.dist(a,b) == 58, "Duplicate or broken edge")
        require(all(len(p) == 2 and all(-232 <= x <= 232 and x % 58 == 0 for x in p) for p in (a,b)),
                "Bad road coordinates")
        require(key == ":".join(f"{int(p[0]/58)},{int(p[1]/58)}" for p in (a,b)), "Road ID mismatch")
        streets[key] = (a,b)
    require(len(streets) == 144, "Street census")
    expected = set()
    for z in range(-4,4):
        for x in range(-4,4):
            b = blocks[f"{x},{z}"]
            require(xyz(b["center"], (58*x+29,0,58*z+29)), "Displaced block")
            for i, (dx,dz) in enumerate(((0,-29),(29,0),(0,29),(-29,0))):
                a,c = streets[b["edges"][i]]
                require([(s+t)/2 for s,t in zip(a,c)] == [58*x+29+dx,58*z+29+dz], "Street mismatch")
            if not b["landmark"]:
                expected.update(b["id"]+":"+slot for slot in ("0","1"))
    require(len(doc["walk_candidates"]) == 256 and
            {w[0] for w in doc["walk_candidates"]} == {f"{k}:{i}" for k in blocks for i in range(4)},
            "Sidewalk census")
    for key,a,b in doc["walk_candidates"]:
        require(point(a) and point(b) and abs(math.dist(a,b)-26)<.002, key+" bad sidewalk")
    require(len(doc["stations"]) == 5, "Missing station")
    for i,(key,name,platform,entrance) in enumerate(doc["stations"]):
        require(key == f"m-line:{i}" and name and xyz(platform,(-232+i*116,12.2825,-58))
                and xyz(entrance,(-223+i*116,1.15,-48)), "M-Line link mismatch")
    sites, pilots = set(), []
    for row in doc["parcels"]:
        key = row["id"]
        require(key in expected, key+" duplicate or unassigned parcel")
        expected.remove(key)
        block, slot = key.split(":")
        x, _, z = blocks[block]["center"]
        x += 10.5 if slot == "1" else -10.5
        require(row["district"] == blocks[block]["district"] and row["use"], key+" district/use")
        require(row["family"] in families["classes"] and
                families["classes"][row["family"]] in families["budgets"], key+" missing family")
        require(point(row["size"]), key+" dimensions")
        w,h,d = row["size"]
        require(0 < w <= 20 and 0 < h and 0 < d <= 32 and xyz(row["front"], (x,.15,z-14.88))
                and xyz(row["rear"], (x,.15,z-14.88+d)), key+" footprint")
        for field in ("model","owner"):
            if field == "model" and field not in row:
                continue
            path = row[field]
            rel = path.removeprefix("res://")
            require(path.startswith(("res://scripts/", "res://assets/models/", "res://scenes/"))
                    and ".." not in rel and "\\" not in rel and (ROOT/rel).resolve().is_relative_to(ROOT)
                    and (ROOT/rel).is_file(), key+" invalid source")
        require(row["boxes"] and all(point(p) and point(size) and min(size)>0
                for p,size in row["boxes"]+row.get("room_boxes", [])), key+" collision")
        for site, name, address in row["sites"]:
            require(site not in sites and name and xyz(address,(x,1.15,z-19.3)), key+" service conflict")
            sites.add(site)
        access = row["access"]
        if access:
            require(point(access[1]),key+" missing entrance")
            if access[0] in ("exchange","walk-in"):
                require(xyz(access[1],row["front"]) and 1 <= access[2] <= w and 2 <= access[3] < h,
                        key+" doorway")
                if access[0] == "walk-in":
                    require(xyz(row["hinge"],(x+1.36,.15,z-14.72)), key+" misplaced hinge")
                    walls = sorted((p[0],size[0]) for p,size in row["boxes"] if abs(p[2]-z+14.75)<.002
                                   and p[1] < 3)
                    require(len(walls) == 2 and abs(walls[1][0]-walls[1][1]/2 - walls[0][0]
                            -walls[0][1]/2-access[2]) < .002, key+" blocked entry")
        if row["priority"] == "pilot":
            pilots.append(key)
            require(row["use"] == "night_shift_repairs" and access[0] == "alley"
                    and xyz(access[1],(-89.65,.14,87.9)) and xyz(row["counter"],(-92.78,1.08,87.11))
                    and len(row["room_boxes"]) >= 16, "Workshop conflict")
    require(not expected and len(sites)==30 and pilots == ["-2,1:0"], "Incomplete survey")


def snapshot():
    doc = load(CAPTURE)
    doc["sources"] = provenance()
    check(doc)
    return doc


def format_atlas(doc):
    fields = []
    for key,item in doc.items():
        content = json.dumps(item,sort_keys=True)
        if key in TABLES:
            content = "[\n    " + ",\n    ".join(json.dumps(v,sort_keys=True) for v in item) + "\n  ]"
        fields.append(f'  "{key}": {content}')
    return "{\n" + ",\n".join(fields) + "\n}\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--live",action="store_true")
    group.add_argument("--snapshot",action="store_true")
    args = parser.parse_args()
    if args.snapshot:
        (CAPTURE.parent / ATLAS.name).write_text(format_atlas(snapshot()),encoding="utf-8",newline="\n")
    else:
        data = load(ATLAS)
        check(data)
        if args.live:
            live = snapshot()
            for key in TABLES:
                require(len(live[key]) == len(data[key]),key+" census changed")
                for i,(a,b) in enumerate(zip(live[key],data[key])):
                    require(a == b, f"Live {key} row {i} differs")
    print("CITY ATLAS PASS")
