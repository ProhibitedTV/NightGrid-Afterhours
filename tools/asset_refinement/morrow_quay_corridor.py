"""Reproducible 2D design overlay only; never read by the game."""
import argparse
import json
import math
from pathlib import Path

import street_network_candidates as study

PILOT = ("3,4", "4,3", "4,2", "4,1", "4,0")
# Source data pins are checked against live repository source by --source-root.
ANCHORS = {
    "central_m_line": (0.0, -58.0),
    "central_m_line_lift": (11.25, -45.98),
    "north_quay_exchange": (-29.0, -203.0),
    "pier_nine_depot": (-203.0, 29.0),
    "bus_inner_west": (-41.0, -112.75),
    "bus_outer_west": (-157.0, -170.75),
}
NORTH_WATER, WEST_WATER = -246.0, -246.0
PIERS = tuple((x, -46.9) for x in (-203., -145., -87., -29., 29., 87., 145., 203.))
FOOTING_HALF_DIAGONAL = math.hypot(1.74/2,1.94/2)
# Cross-section: tow path/footways and curb furnishings are outside the
# 14 m collector pavement; the reserved maneuver envelope is conservative.
COLLECTOR = {"paved_m": 14.0, "traffic_lane_m": 3.25, "sidewalk_clear_m": 2.4,
             "furniture_m": 1.2, "design_kph": 30, "envelope_half_width_m": 10.6}
ARTERIAL = {"paved_m": 18.0, "traffic_lane_m": 3.25, "sidewalk_clear_m": 3.0,
            "furniture_m": 1.2, "design_kph": 35, "envelope_half_width_m": 13.2}
STOPPED_TURNS = (("4,2", "4,3", "5,2"), ("5,2", "4,3", "4,2"))
STOPS = {"transfer_feeder": (3.6, -91.0), "market_feeder": (3.6, -208.0)}
STOP_BOXES = {"transfer_feeder": (2.0, -102.0, 5.2, -80.0),
              "market_feeder": (2.0, -219.0, 5.2, -197.0)}
DOCK_LOADING = (-55.0, -181.0, -40.0, -177.8)
WALK_LINKS = {
    # Conceptual crossing and ramp alignment, not collision certification.
    "station_walk": ((11.25,-45.98),(11.25,-69.0),(8.0,-74.0),(8.0,-91.0),(5.2,-91.0)),
    "market_walk": ((-29.0,-203.0),(-16.0,-203.0),(-15.0,-193.0),
                    (-12.0,-193.0),(2.0,-193.0),(8.0,-193.0),(8.0,-208.0),(5.2,-208.0)),
}
CROSSINGS = {"Market south approach": ((-12.0,-193.0),(2.0,-193.0)),
             "Station south approach": ((8.0,-74.0),(8.0,-91.0))}
FRONTS = {"transfer_corner": {"position": (11.0,-76.0), "status": "survey_required",
                             "room": "public concourse with a sheltered entrance and lift access"},
          "market_service": {"position": (-29.0,-203.0), "status": "existing_walk_through_market",
                             "room": "covered market aisles; preserve actual corners, stalls and entry flows"}}


def validate_current_sources(root: Path) -> None:
    from re import search
    rail = (root / "scripts/rail_system.gd").read_text(encoding="utf-8")
    traffic = (root / "scripts/traffic_system.gd").read_text(encoding="utf-8")
    world = (root / "scripts/world_plan.gd").read_text(encoding="utf-8")
    perimeter = (root / "scripts/city_perimeter.gd").read_text(encoding="utf-8")
    basin = (root / "scripts/slip_basin.gd").read_text(encoding="utf-8")
    # The two named campaign planes meet at z = -246. The shared
    # campaign datum is distinct from Assembly's regional -1.15 m.
    if not all((
        search(r'(?m)^const TRACK_ROW = -1$', rail),
        search(r'(?m)^const TRACK_Z = TRACK_ROW \* Plan\.BLOCK_SIZE$', rail),
        search(r'(?m)^const GRID_RADIUS = 4$', world),
        'const Plan = preload("res://scripts/world_plan.gd")' in rail,
        'const Road = preload("res://scripts/morrow_street_graph.gd")' in rail,
        'const PIER_SETBACK = 11.1' in rail and 'Vector3(1.74, 0.44, 1.94)' in rail,
        # Re-surveyed eight 58 m street midpoints from -203 to +203.
        'for column in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS):' in rail,
        'var start := Vector2i(column,TRACK_ROW)' in rail,
        'var edge := Road.legacy_edge_id(start,start+Vector2i.RIGHT)' in rail,
        'var street: Dictionary = Road.streets()[edge]' in rail,
        'var x: float = (street.start.x+street.end.x)*.5' in rail,
        'Vector3(x, 0.22, TRACK_Z + PIER_SETBACK)' in rail,
        'const LIFT_X = 11.25' in rail and 'const LIFT_Z = 12.02' in rail,
        '[-4*Plan.BLOCK_SIZE, -2*Plan.BLOCK_SIZE, 0.0, 2*Plan.BLOCK_SIZE, 4*Plan.BLOCK_SIZE]' in rail,
        '"BRICKWATER CROSSING", "CENTRAL EXCHANGE", "HELIX TERMINAL"' in rail,
        'Vector3(-41.0, 1.75, -112.75)' in traffic,
        'Vector3(-157.0, 1.75, -170.75)' in traffic,
        search(r'(?m)^const BLOCK_SIZE = 58\.0$', world),
        '"-1,-4": "NORTH QUAY EXCHANGE"' in world,
        '"-4,0": "PIER NINE DEPOT"' in world,
        'const SlipBasin = preload("res://scripts/slip_basin.gd")' in perimeter,
        search(r'(?m)^const SEA\s*=\s*-0?\.560*[ \t]*$', basin),
        search(r'(?m)^\s*_water\("NorthQuay_OpenHarbor", Vector3\(-85\.0, SlipBasin\.SEA, -658\.0\),'
               r'\s*Vector2\(1970\.0, 824\.0\)\)', perimeter),
        search(r'(?m)^\s*_water\("WestDocks_OpenHarbor", Vector3\(-658\.0, SlipBasin\.SEA, 327\.0\),'
               r'\s*Vector2\(824\.0, 1146\.0\)\)', perimeter),
    )):
        raise ValueError("Live anchor or waterfront source changed; resurvey before publishing overlay")


def _dist(p, q):
    return math.dist(p, q)


def _line_length(path):
    return sum(_dist(a, b) for a, b in zip(path, path[1:]))


def _length(pts, a, b):
    return _dist(pts[a], pts[b])


def _point_segment(p, a, b):
    x, z = b[0]-a[0], b[1]-a[1]
    t = max(0.0, min(1.0, ((p[0]-a[0])*x+(p[1]-a[1])*z)/(x*x+z*z)))
    return _dist(p, (a[0]+x*t,a[1]+z*t))


def _turn(pts, a, b, c, radius):
    p, q, r = pts[a], pts[b], pts[c]
    u = (q[0]-p[0], q[1]-p[1])
    v = (r[0]-q[0], r[1]-q[1])
    dot = sum(x*y for x, y in zip(u, v)) / (math.hypot(*u) * math.hypot(*v))
    deflection = math.acos(max(-1, min(1, dot)))
    tangent = radius * math.tan(deflection/2)
    available = min(math.hypot(*u), math.hypot(*v)) / 2 - 8.0
    return {"turn": [a, b, c], "radius_m": radius, "deflection_deg": round(math.degrees(deflection), 2),
            "tangent_m": round(tangent, 2), "available_m": round(available, 2),
            "fits_reserved_tangents": tangent <= available}


def build(network=None):
    network = study.build() if network is None else network
    labels = study.validate(network)
    pts = network["nodes"]
    edges = {frozenset((e["a"], e["b"])): e for e in network["edges"]}
    selected = []
    for a, b in zip(PILOT, PILOT[1:]):
        e = edges.get(frozenset((a,b)))
        if not e:
            raise ValueError("Corridor lost a parent-network edge")
        kind = "arterial" if len(selected) == 0 else "collector"
        section = ARTERIAL if kind == "arterial" else COLLECTOR
        water_m = min(min(pts[a][0], pts[b][0])-WEST_WATER,
                      min(pts[a][1], pts[b][1])-NORTH_WATER)-section["envelope_half_width_m"]
        if water_m < 3:
            raise ValueError("Land buffer to simulated seawater is under 3 m")
        selected.append({"a": a, "b": b, "class": kind, "length_m": round(_length(pts,a,b),2),
                         "water_buffer_m": round(water_m,2), "section": dict(section)})
    rail_audit = []
    for e in selected:
        a, b = (pts[e[key]] for key in ("a", "b"))
        pier = min(PIERS, key=lambda p: _point_segment(p, a, b))
        margin = _point_segment(pier, a, b)-FOOTING_HALF_DIAGONAL-e["section"]["envelope_half_width_m"]
        rail_audit.append({"edge": [e["a"],e["b"]], "nearest_footing": list(pier),
                           "margin_m": round(margin, 2), "hold_for_realignment": margin < 0})
    if not rail_audit[0]["hold_for_realignment"] or any(e["hold_for_realignment"] for e in rail_audit[1:]):
        raise ValueError("Footing disposition changed: resurvey before extending the overlay")
    for a, b in (("4,3","5,2"),("4,0","3,0"),("4,0","5,0"),("3,1","4,1")):
        if frozenset((a,b)) not in edges:
            raise ValueError("Expected tie-in or loading approach disconnected")
    bus_turns = [_turn(pts, *PILOT[:3], 12.0), _turn(pts, *PILOT[-2:], "3,0", 12.0)]
    blocked = [_turn(pts, *triple, 12.0) for triple in STOPPED_TURNS]
    if not all(t["fits_reserved_tangents"] for t in bus_turns) or any(t["fits_reserved_tangents"] for t in blocked):
        raise ValueError("Candidate turning reserve or signed turn restriction changed")
    spacing = _dist(*STOPS.values()) # both sites lie on the same straight alignment
    if not 105 <= spacing <= 145:
        raise ValueError("Feeder spacing outside the compressed-game corridor target")
    for f, (left, back, right, front) in STOP_BOXES.items():
        site = STOPS[f]
        if not (left <= site[0] <= right and back <= site[1] <= front
                and 3.15 <= right-left <= 3.25 and front-back >= 22):
            raise ValueError("Stop platform or bay dimensions changed")
        if any(back-5 < pts[i][1] < front+5 for i in PILOT[1:]):
            raise ValueError("Feeder bay overlaps a junction keep-clear zone")
    if min(min(_dist(p,q) for p in WALK_LINKS["market_walk"]) for q in
           ((DOCK_LOADING[0], DOCK_LOADING[1]), (DOCK_LOADING[2],DOCK_LOADING[3]))) < 9:
        raise ValueError("Loading conflicts with public walking route nodes")
    return {"status": "offline_design_only", "coordinate_system": "metres, +x east, +z south",
            "network_metrics": labels, "nodes": pts, "parent_edges": network["edges"],
            "selected_edges": selected, "anchors": ANCHORS, "walk_links": WALK_LINKS,
            "crossings": CROSSINGS, "stops": STOPS, "stop_boxes": STOP_BOXES, "fronts": FRONTS,
            "loading": DOCK_LOADING, "rail_footing_audit": rail_audit, "geometry_gate": {
                "centerline_length_m": round(sum(e["length_m"] for e in selected), 2),
                "collector_only_m": round(sum(e["length_m"] for e in selected[1:]), 2),
                "min_water_buffer_m": min(e["water_buffer_m"] for e in selected),
                "proposed_feeder_spacing_m": spacing, "market_walk_length_m": round(_line_length(WALK_LINKS["market_walk"]),2),
                "station_walk_length_m": round(_line_length(WALK_LINKS["station_walk"]),2),
                "allowed_turn_geometric_checks": bus_turns,
                "blocked_turn_geometric_checks": blocked},
            "unverified": ["collision footprints", "grade and drainage", "rail pier clearances",
                           "3D swept paths / reversing", "walking and terrain certification", "save migration"]}


def draw(plan):
    # Central-to-quay crop in the same world axes as the 464m city plate.
    def xy(p):
        return (68 + (p[0]+135)*2.24, 140 + (p[1]+257)*2.24)
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="1180" height="820" viewBox="0 0 1180 820">',
        '<rect width="1180" height="820" fill="#11181e"/>',
        '<style>text{font-family:DejaVu Sans;fill:#eef2ee}.small{font-size:16px;fill:#b1c1c4}.mono{font-family:monospace;font-size:17px;fill:#9ccdd0}.m{font-size:21px;font-weight:bold}</style>',
        '<text x="47" y="39" class="mono">NIGHTGRID AFTERHOURS  /  MORROW BAY V3</text>',
        '<text x="46" y="91" font-size="44" font-weight="bold">Central Exchange to North Quay</text>',
        '<text x="49" y="117" class="small">FIRST CORRIDOR STUDY · OFFLINE ONLY · REAL GAME ANCHORS, PROPOSED STREETS</text>',
        '<defs><clipPath id="map"><rect x="48" y="133" width="640" height="612" rx="10"/></clipPath></defs>',
        '<rect x="48" y="133" width="640" height="612" rx="10" fill="#233238"/>',
        '<g clip-path="url(#map)">',
        f'<rect x="48" y="133" width="640" height="{xy((0,NORTH_WATER))[1]-133:.1f}" fill="#24627a"/>']
    def segment(p, q, c, w, dash=""):
        a,b=xy(p),xy(q)
        parts.append(f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" stroke="{c}" stroke-width="{w}" stroke-linecap="round" {dash}/>')
    for e in plan["parent_edges"]:
        c,w={"local":("#51666c",3),"collector":("#83989b",4),"arterial":("#ba9454",5),"quay":("#65acb7",6)}[e["class"]]
        segment(plan["nodes"][e["a"]],plan["nodes"][e["b"]],c,w)
    for e in plan["selected_edges"]:
        segment(plan["nodes"][e["a"]],plan["nodes"][e["b"]],"#efb878" if e["class"]=="arterial" else "#efe1a2",8,
                'stroke-dasharray="8 7"' if e["class"]=="arterial" else "")
    segment((-135,-58),(145,-58),"#ad92db",3,'stroke-dasharray="8 6"')
    def box(bounds,c):
        a,b=xy(bounds[:2]),xy(bounds[2:])
        parts.append(f'<rect x="{a[0]:.1f}" y="{a[1]:.1f}" width="{b[0]-a[0]:.1f}" height="{b[1]-a[1]:.1f}" fill="{c}" rx="2"/>')
    box(plan["loading"],"#e59479")
    for bounds in plan["stop_boxes"].values(): box(bounds,"#58cacb")
    for path in plan["walk_links"].values():
        for a,b in zip(path,path[1:]): segment(a,b,"#b8e590",3)
    for a,b in plan["crossings"].values():
        segment(a,b,"#f9f1db",6,'stroke-dasharray="2 5"')
    p=xy(plan["rail_footing_audit"][0]["nearest_footing"])
    parts.append(f'<circle cx="{p[0]:.1f}" cy="{p[1]:.1f}" r="10" fill="#c3494f" stroke="#fff5e3" stroke-width="2"/>')
    parts.append(f'<text x="{p[0]-114:.1f}" y="{p[1]+28:.1f}" style="font-size:15px;paint-order:stroke;stroke:#19272c;stroke-width:5px;fill:#ffd4bc">Pier conflict: hold diagonal</text>')
    for k, dx, dy, c in [("central_m_line",13,3,"#e1cef8"),("north_quay_exchange",-180,-20,"#bcf0cb"),
                          ("bus_inner_west",-105,24,"#b1c8ca")]:
        p=xy(plan["anchors"][k]); label={"central_m_line":"Central Exchange M-Line", "north_quay_exchange":"North Quay Exchange",
                                        "bus_inner_west":"Existing inner-loop stop"}[k]
        parts.append(f'<circle cx="{p[0]:.1f}" cy="{p[1]:.1f}" r="5.5" fill="{c}" stroke="#15272b" stroke-width="2"/>')
        parts.append(f'<text x="{p[0]+dx:.1f}" y="{p[1]+dy:.1f}" style="font-size:15px;paint-order:stroke;stroke:#19272c;stroke-width:5px;fill:{c}">{label}</text>')
    parts.append('</g>')
    parts += ['<text x="63" y="156" class="mono">NORTH ↑</text>',
              '<text x="505" y="156" class="small">SIMULATED HARBOR</text>',
              '<line x1="502" y1="716" x2="632" y2="716" stroke="#ecf1ed" stroke-width="2"/>',
              '<line x1="502" y1="711" x2="502" y2="721" stroke="#ecf1ed" stroke-width="2"/>',
              '<line x1="632" y1="711" x2="632" y2="721" stroke="#ecf1ed" stroke-width="2"/>',
              '<text x="534" y="708" class="small">58 m</text>']
    rows=[
      ("01  Street hierarchy", ["Build the quay collector first.", "Hold the diagonal at the rail footing.", "Keep the rail straight and in service."]),
      ("02  Separate the curb jobs", ["Two proposed feeder bays, 117 m apart.", "Market loading off the collector; public", "walking follows a different approach."]),
      ("03  Ground-floor places", ["Keep existing market stalls and rail lifts.", "New frontages need a real usable room,", "doorway, clear route and a way back out."]),
      ("04  Gates before a 3D pilot", ["Check grades, piers, turning sweeps,", "accessible crossings and live collision.", "Preserve save anchors; no grid cutover here."]),
    ]
    for i,(heading, details) in enumerate(rows):
        y=166+i*113
        parts.append(f'<rect x="714" y="{y-22}" width="421" height="103" rx="9" fill="#1b272e"/>')
        parts.append(f'<text x="729" y="{y+3}" class="m">{heading}</text>')
        for j,s in enumerate(details):
            parts.append(f'<text x="731" y="{y+28+j*21}" class="small">{s}</text>')
    for i,(c,label) in enumerate([("#efe1a2","Pilot collector"),("#efb878","Held diagonal"),("#58cacb","Proposed feeder bay"),("#b8e590","Walk links"),("#e59479","Separate loading"),("#ad92db","Existing M-Line")]):
        xx=714+(i%2)*205; yy=621+(i//2)*33
        parts.append(f'<line x1="{xx+8}" x2="{xx+32}" y1="{yy}" y2="{yy}" stroke="{c}" stroke-width="5"/>')
        parts.append(f'<text x="{xx+41}" y="{yy+5}" class="small">{label}</text>')
    parts.append('<text x="48" y="786" class="small">This is a tested 2D overlay, not a playable road, terrain survey, or approved vehicle swept path.</text>')
    parts.append('</svg>')
    return '\n'.join(parts)+'\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    validate_current_sources(args.source_root)
    out = args.out.resolve()
    if out.is_relative_to(args.source_root.resolve()):
        raise ValueError("Write candidate outputs outside the game checkout")
    data = build()
    out.mkdir(parents=True, exist_ok=True)
    (out/"corridor.json").write_text(json.dumps(data, indent=2)+"\n",encoding="utf-8")
    (out/"corridor.svg").write_text(draw(data),encoding="utf-8")
    print(json.dumps(data["geometry_gate"], indent=2))


if __name__ == "__main__":
    main()
