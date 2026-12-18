# Physical furniture audit — first city pass

Source inspection on main after #792 and #793, not native visual or exhaustive runtime certification.

| Location / object | Current source evidence | Disposition |
| --- | --- | --- |
| HQ imported task chairs | Original visual-only MultiMesh; #795 adds fitted shapes and preserves named ground analyst bodies | #795 CI required |
| Ground public visitor bench, breakroom table/casework/two dining chairs | Explicit collision in synaxis_office.gd | Preserve; future actual approach sweeps |
| Employee collaboration tables, soft seating, printer alcove cabinets | _solid in synaxis_workfloor.gd | Existing physical envelopes; seat/back extent and routes require further fit review |
| Executive lounge sofas, coffee tables, cabinet | _solid in synaxis_executive_floor.gd | Existing physical envelopes; inspect backrest edges, not only center |
| Basement server racks, workbench and desk | _solid in synaxis_basement.gd | Preserve server aisle and recovery paths |
| Horizon Gardens / Afterhours ordinary benches | Previously _detail only, approved primitive fallback; imported bench variants quarantined | This PR: exact shared seat/back/leg datums, one parcel-owned physics body with cached boxes, phase 0 installation, no render or RNG changes |
| Ordinary street bins, planters, bollards | anubis_street_furniture.gd explicitly visual-only; fallback _detail in city_details.gd | Open gap. Fit approved actual AABBs, preserve pedestrian clearance, register at initial stage rather than phase 3. Do not add blockers to grates/flat trim. |
| Street vendors, ordinary crates, West Docks raised cargo and landmark public furniture | Some _detail-only, Southworks physical exceptions | Separate geometry and route review needed; avoid blanket AABBs over open service areas |
| Central Exchange scanned props and Southworks cargo | Existing dedicated collision in central_exchange_street_kit.gd and city_details.gd | Preserve certified collision and lifecycle |
| Lantern Cup | lantern_cup_hero.gd explicitly supports solid fitted furniture | Verify each authored call site and actual player routes; do not infer complete coverage from helper |
| Remaining bars, clubs, apartments, shops, civic interiors | Not exhaustively inspected or certified | Inventory each playable room, pair solid visual geometry with physical owner, sweep contacts and intended circulation, check streaming/unload and interaction anchors |

City bench CI exercises an actual new parcel's initial physical stage, body identity after visual completion, real player-sized capsule overlaps and clear-approach sweeps for both districts. Existing preflight already executes the extended street furniture smoke. Collision shapes are exact visual primitive boxes, shared via existing shape cache; no per-object process, new art, dynamic rigid bodies, or normal-frame asset loads. Initial stage may briefly precede visuals as with existing parcel shells. Native frame pacing and walkable-route regression checks remain necessary; no city-wide certification yet.

No character pin, accepted lighting, HQ staircase, campaign revision or Anubis execution changes.
