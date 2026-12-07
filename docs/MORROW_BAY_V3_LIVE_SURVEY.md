# Morrow Bay v3: native street and parcel screen

Advances [the street morphology plan](MORROW_BAY_STREET_MORPHOLOGY.md) and [v3 slice 02](MORROW_BAY_V3_REDEVELOPMENT.md). This is an offline screening tool, not a change to the playable road network, zoning, saves or Chapter One.

## Run on a disposable QA profile

Use an isolated checkout and Godot user profile. Import the project before running:

```sh
godot --headless --path . --editor --import
godot --headless --path . --script tools/survey_morrow_bay.gd -- user://survey-main.json
python -B tools/asset_refinement/screen_street_candidates.py /path/to/qa/profile/survey-main.json > street-screen.json
python -B -m unittest discover -s tools/asset_refinement -p test_screen_street_candidates.py
```

The survey instantiates the normal main scene with gameplay processing disabled. It queries live venue and service interactions, checks their map pins, includes rail entrances, bus stops, start/recovery, the Synaxis street entrance, Lantern home and garage access, and both courier catalogs. Collision comes from actual streamed static box shapes, not visual mesh bounds. Transformed corners supply conservative world X/Z envelopes. One city block is surveyed at a time through the existing streaming focus method. Bus-stop indices and scene-node paths are diagnostics, not permanent v3 IDs.

The screen intersects the draft paved width with those envelopes and flags points within the pavement plus a 3 m review buffer. It separately lists non-box shapes it cannot project. A clean result is **not** walkthrough or drivability proof: the first pass excludes non-streamed collision such as rail supports and signal masts, non-box footprints, lane and turning sweeps, grades, sidewalks beyond the entered margins, and story triggers not listed above. Actual access to a protected point is not proven by recording its location.

## Exact-main baseline on Anubis

Main `827645807d732096cb44329d3c49ed58b526cd3d`, Godot 4.7.2 headless: **75 anchor records, all 64 blocks, 3,950 box colliders, 30 blocks maximum resident**. Two native runs produced byte-identical JSON (SHA-256 06b738450e4caeb77a1894ca39781538dbc4a0a8b28f23c40bbdf01625e4287). Seventeen non-box shapes are reported separately. The 139 concept segments were compared offline. All seven diagonal segments flagged streamed colliders, and six also flagged protected points. Conflicts include the Cold Chain 09 destination, a bus stop, Ink & Tonic and existing courier points. Do not activate the proposed diagonal as drawn.

## First playable pilot

Inspect **Afterhours (0,2)** first as a parcel-only redevelopment, not a new junction. The 42 m by 42 m working inset (`X 8–50 m, Z 124–166 m`) is 11.25 m from the nearest surveyed point, bus stop 4. Keep the outer 8 m and the bus stop approach untouched. This is a candidate, not a construction release: check non-streamed obstructions, service and utility entrances, and legal access before authoring. Next, fit one believable mid-block service lane and courtyard with rear doors; leave existing road centerlines, parcel IDs and transit behavior intact. Walk the sidewalk and courtyard, verify collision and turning clearances, and take matched native frames and performance measurements before promotion.
