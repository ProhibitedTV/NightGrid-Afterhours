# Glassline remaster, phase 1

Cascadia direction: historic Bay Area-inspired street network, coastal climate, corporate redevelopment with varied podiums/setbacks rather than a generic grid of towers. Preserve the current playable Synaxis route while developing a district-scale successor. Refer to the Cascadia master plan and street morphology survey; do not duplicate actual geography.

## Runtime candidate

Launch with `-- --glassline-landscape` after Godot engine options. The opt-in pilot uses already committed Anubis botanical LOD resources for 18 street date palms, four Helix Terminal trees, and 60 planter plants. Outside Glassline, existing vegetation and deterministic collision are unchanged; no additional street trees, lights or per-frame scripts. Full-city `--botanical-bank` remains separate. Capture matched Forward+ Vulkan baseline and candidate at HQ arrival and Helix Terminal, day/night and wet weather; measure frame p95/p99 and GPU timing before making it default. Existing LOD batches and imported source geometry are not certified photorealism.

## Art department reuse

Six existing Night 2 Glassline LOD2 models are staged under the export-excluded QA candidate tree, with exact original blob IDs, SHA256, dimensions, and intended sites in the orientation contract: atrium planter, lobby directory, inspection table, executive desk organizer, conference power pod and floor drain. These are review-only: original records explicitly report unresolved orientation/scale. Seven signed views per model are required before deciding axis correction, fit and whether to promote higher-quality LODs. No new generation and no warehouse-wide import. Do not instantiate rejected candidates in gameplay. Reorder only when the existing source fails the target.

## District morphology follow-up

Use surveyed footprints for a larger Synaxis podium and adjoining landscaped civic plaza, short pedestrian connections and distinct service access. Keep stable business, mission and property IDs. Start with a surveyed neighboring lot, then a collector intersection. A separate road graph must own lane geometry, signals, pedestrian routing and minimap; 58m streaming buckets must not define street alignments. Existing candidate district GLBs from the local production run require verified intake before installation. Historical pre-alpha save migration is waived per #200; incompatible saves must be rejected gracefully and retained on disk, and new saves remain reliable. No new road topology is activated by this PR.
