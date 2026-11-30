# Synaxis expanded podium, first physical candidate

The 900 m² plan in `qa-candidates/synaxis-podium/ground-plan.json` uses world datum (68.88,-43.88), matching the campus survey. Local X=0..30, Z=0..30; north at Z=0. The public entrance remains at world X=76.50. This is an isolated architectural blockout, excluded from gameplay exports. No production art or approved bake is claimed.

13 nonoverlapping gross rooms allocate the entire footprint. A 4 m gross circulation spine connects the secure workspaces to a dedicated lift lobby, breakroom, records, staff stair, department, meeting rooms and restrooms. The public lobby, visitor reception and security office are connected on the street side of a single 2.6 m badge-controlled aperture. Staff and service exit apertures are separated from the main entrance; real doors, egress hardware and access policies remain to be authored. Wall thickness is 200 mm, clear height 3.35 m, door head 2.50 m. The room allocations are not a building-code certification or finished clear area.

Run the collision and access regression from a normally imported checkout:
```powershell
& $godot --headless --path . --script res://tests/synaxis_podium_layout_smoke.gd
```
The test checks physical ray clearance at three positions per opening, lintels, badge unlock, closed-gate interior connectivity, and all three exterior apertures. No native capsule traversal, stairs, lift machinery, room equipment, exterior access-control policy, facade or lighting validation yet. The candidate is not a replacement for the existing chapter.

Next author the vertical core, fit the actual office assets to the clear room dimensions, provide distinct door/egress assemblies, transfer the current quest and cast anchors, and redesign parking/neighbor parcels before activating the campus. Preserve mission and business identities. Do not use the blockout's primitive geometry as finished art.
