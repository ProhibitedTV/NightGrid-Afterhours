# Canonical Morrow Bay — New Game and saves

Every New Game starts the same city. The permanent outer-lot and core facade assignments are explicit in `scripts/world_plan.gd`, frozen from the historical default layout to preserve its existing building dimensions and sightlines. City dressing and flora use fixed deterministic placement rules and do not accept session overrides. No new city seed is generated or shown to the player.

Save version 2 stores `layout_id: morrow-bay`, the layout revision and mutable gameplay state. No saved `seed` or per-save `world_manifest` is accepted. Old v1 development slots are incompatible; Continue is disabled and New Game leaves old bytes intact until the first new save. No migration or automatic deletion. The fixed diagnostic compatibility getter and legacy placement signatures remain for old capture/test scripts; random-number generators used for fixed scenery and gameplay are not a player-selectable layout input.

Preview 8 writes a paired `layout_digest` and `simulation_seed`. The digest
binds the save to the reviewed [spatial tables](world/REGISTRY.md). The
positive 31-bit seed controls traffic and the civic incident schedule.
Continue restores it before those systems are built. Prior v2 saves without
either field keep their original simulation default of 834726. A partial
stamp or a different digest is incompatible.

Each city keeps its own set of requested open swing doors. Only ordinary
doors that differ from closed are stored in `open_doors`, keyed by
`i,j:slot`. The workshop and leased apartment retain their own v2 booleans.
CityDetails binds the leaf when staging collision, before decoration.
A loaded door restores in place. Unloaded doors have only weak references.
Threshold safety can reopen a leaf to avoid trapping the player. A newly
created world starts empty. This adds no new audio event. Hydration is
silent and user operations keep the existing interaction audio.

The current atlas still builds streamed reusable meshes; full site-by-site hand authoring remains ongoing. Test two new games, fixed parcel profile assignments, rejected old saves, atomic v2 save/restore, streaming and native Windows startup before calling the migration complete.
