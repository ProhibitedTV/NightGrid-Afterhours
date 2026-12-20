# Motion Print · Morrow Bay

Original NightGrid campaign artwork and Blender fixtures. No advertising footage, third-party brand marks or external animation clips. The city’s night-light owner dims the screens as the sky darkens. They are silent and do not introduce narration, UI, gameplay interactions or new audio events.

| Campaign | Art and motion | Period |
| --- | --- | --- |
| Blue Hour | A translucent ribbed medusa contracts while plankton rises behind the club lettering. | 8 s |
| Moon Noodles | Chopsticks lift the strands over a red lacquer bowl. Steam curls above it. | 6 s |
| Volt Cola | A chilled can rocks under a strip light, with bubbles rising past its shoulders. | 9 s |
| North Quay | A harbour ferry crosses an illustrated inlet under a flock of gulls. | 12 s |
| Synaxis Omnisystems | A moving band of interference colours surrounds the company's stationary seal. | 15 s |

## Sources and production

- Run `py -3.11 tools/art/paint_motion_print.py` with NumPy and Pillow. It draws the original illustrations, grain, markings and titles from paths and analytic surfaces. The type uses the project's [DejaVu Sans Condensed Bold](../../../art/synaxis/DejaVu-LICENSE.txt). The Synaxis seal follows the [house identity](../../../art/synaxis/README.md) and the can reinterprets the [vending mark](../../../vending/products/soda.svg).
- Run `blender --background --factory-startup --python-exit-code 1 --python tools/art/author_motion_cabinets.py` with Blender 5.3. Closed steel sections, braces, hoods, cap plates, standoffs and brackets are baked into a single object per mount. A second UV-mapped surface carries the opaque display. Import generates LODs and shadow meshes. The steel reuses albedo, ARM and normal maps from the project's [Crane Gear texture set](../crane_gear/SOURCE.json), Poly Haven blue_metal_plate, CC0 1.0.
- Import with Godot 4.8. Each 1536 × 1536 BC7 atlas contains backdrop, subject, type and secondary action with 12-pixel gutters. The shader recomposes these layers for portrait and landscape. Five shared materials, a single hardware material and deterministic site offsets keep repeated bookings out of sync. No per-frame CPU animation, video decoder, viewport, physics body, new light or save record. Only the housing casts shadows.

| Assembly | Display in metres | Source triangles including face | Attachment |
| --- | --- | ---: | --- |
| pier | 4 × 8 | 1,826 | Existing blank interval between the two side window banks above the 8.2 m shop return |
| roof | 11.6 × 5.8 | 3,698 | Braced on the existing roof slab behind the parapet |
| concourse | 7.2 × 3.6 | 1,406 | Underside of the platform at 11.86 m, clear of the lift and passenger signs |

The lot list is in `scripts/motion_sites.gd`. Lot fixtures retire with the streamed block. Station signs belong to the permanent Brickwater Crossing, Central Exchange and Helix Terminal platforms. The city owns the shared finish and clock bindings. In the connected campaign each regional commercial square also has one smaller truss attached to its existing Arcade or Foundry shop. The membrane height follows author_high_street.py. These six signs share the shop's visibility range. Run `godot --headless --path . --script res://tests/motion_print_smoke.gd` to check coverage, clearance, restoration, sharing and dimming.
