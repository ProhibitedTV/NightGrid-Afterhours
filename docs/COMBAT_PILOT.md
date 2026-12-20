# Campaign equipment

The journal’s inventory section routes to Breakline Arms in Brickwater and Southline Arms in Southworks. Enter the shop and use the same interaction at the counter with weapons stowed and no heat. Breakline sells the twin-barrel Breaker D2 for $295. Southline sells the Rook S16 for $385. Review a price, then confirm to pay from campaign cash. Changing the selection cancels review. Either shop can replenish any owned weapon. A partial refill costs only the rounds received.

The starter Vanta P8 and Coilbreak R4 keep their existing `pulse` and `arc` identifiers, statistics and reserves. The optional `weapons.owned` list adds purchased slots to v1 saves. The game restores holstered. All four use the same existing shot, heat, impact and reload systems. The [asset notes](../assets/models/nightgrid/ironwork/SOURCE.md) describe mesh and audio provenance.

1. On foot, Q or D-pad Left cycles through owned weapons and holstering. Hold RMB or LT to aim over the shoulder. LMB or RT fires once per press while aiming. Z or D-pad Up reloads.
2. Both starter weapons are available immediately. The equipment card shows loaded and reserve counts. The journal lists owned models. A centre-screen sight indicates aiming and confirms vehicle impacts.
3. Actual Godot raycasts respect solid collision from both view and player origin. Existing player-owned/street vehicles and police cruisers can be damaged down to their existing condition floor. Disabled police no longer chase or apply contact damage. Shots raise the existing police heat. Crew encounters follow the existing [territory rules](CASCADIA_CREWS.md).

## Radial selector
C / R3 opens the modal equipment wheel on foot outdoors. Simulation pauses, preserving magazine, reserve, cooldown and reload timing. The active weapon is initially selected. Point with mouse/right stick, use arrows/D-pad or keyboard 1–5 for available slots. Click a sector or Enter/A confirms, Esc/RMB/B or C/R3 cancels. The center is a dead zone. No equipment changes until confirm. Switching items cancels an in-progress reload without spending ammunition. Closing always requires release of the fire trigger before discharge. Q / D-pad Left quick-cycle remains. Screen-relative drawing scales with viewport. Native legibility, physical controller and 720p/1080p/ultrawide review remain required.
