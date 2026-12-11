# North Quay market route R1: actual Main preview

A QA-only 3D material and placement candidate in the playable Main scene. It uses the real market stalls, actual surrounding buildings and streets, and an isolated QA user directory. No graybox geometry, new collision, added shadows/lights, production launch flags, player save schema, traffic, AI routing, minimap, vehicle path handoff or default world script is changed.

The local preview edge is versioned as `morrow-north-quay-market-r1`: one 28 m market stretch at X −5 from Z −192 to −220, with two 12 m eased ties that meet the existing road center at X 0 / Z −180 and −232. The route includes a 53-station centerline and explicit legacy anchors as local QA node metadata. Only the previously measured two-lane 6.5 m throat is surfaced, not the conflict-prone 14 m full-width fixture. Original pavement stays in place. Flush edge ribbons and aligned crosswalk paint are visual-only; don't treat them as new curb collision, approved beacon/signaling, or an accessible raised crossing.

Run with the real project imported and a display:

```sh
audit="$(mktemp -d /tmp/quay-placement-audit.XXXXXX)"
export XDG_DATA_HOME="$audit" XDG_CONFIG_HOME="$audit"
godot --path . --script res://tools/qa/quay_market_route_preview.gd -- --capture "$audit/preview.png"
godot --path . --script res://tools/qa/quay_market_route_preview.gd -- --baseline --capture "$audit/original.png"
```

Add `--crossing-eye` for the fixed driver-eye review, or `--headless` before `--path` to run only the 106 placement rays and graph endpoints. Without a screenshot path the display stays open for inspection. The #833 physical route proof is required alongside this capture, but adding the visual treatment does not promote any road to production. A separate approval would require post-layout traffic routing, genuine vehicle steering and ground/crossfall, operational loading and preservation of real interiors, plus native performance and visual reviews.
