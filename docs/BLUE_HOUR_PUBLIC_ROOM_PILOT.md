# Blue Hour public-room pilot

This branch is a separate, reversible response to the density pilot's artistic
acceptance review. It changes neither production defaults nor the city layout.
The old 3.35 m-deep display vestibule stays the default. In the isolated
`--blue-hour-public-room` build, the existing walk-in still has the original
2.84 m doorway, glass, canopy and curb approach; a 5.44 m-wide room opens behind
the entrance foyer, ending 6.75 m inside the existing parcel.

- Blue Hour is a box office and backline service rather than a decorative brick
  pocket. Arrive from the street, walk left for the gear returns bench and
  right for the ticket/sound desk, and reach a real set-time board. Normal
  interact shows the area-specific information; no synthetic currency,
  purchase flow, newly placed actors, or claimed full concert interaction.
- The separate 4.8 preview creates furniture and envelope collision in
  stage zero. It adds no shadow casters or runtime tick to the room; one
  light anchors under the real rear lens within the existing eight-light pool.
- Uses retained source steel/concrete textures and original repo instruments
  (source/provenance in the instruments/music files). The actual imported
  frontage and materials remain; only superseded rear infill and attached
  old display fixtures are clipped in the opt-in copy. No input save migration,
  roofline movement or public routing changes.
- Use a fresh isolated user-data directory. Indoor location round-trip testing
  uses the real canonical snapshot constructor/validator but does not write a
  live save. The production save checkpoints remain unmoved. Do not share
  preview-only snapshots between opt-in and default modes.

## Reviewer commands

In a clean disposable project and private fixture profile, import the project
with official Godot 4.8 and use `BLUE_HOUR_ROOM_OUT` for the absolute output path.
The three commands are:

```text
godot --headless --path . --script res://tests/central_blue_hour_public_room_smoke.gd -- --blue-hour-public-room
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_blue_hour_room.gd
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_blue_hour_room.gd -- --blue-hour-public-room
```

Judge matching sidewalk and threshold views, then walk to both usable stops,
read the boards, move around the furniture, and take both exit sightlines.
At minimum, accept the furnishing and enclosure in noon and dusk RTX Forward+
frames, validate the normal controller/room fit and measure the matching drive
past the unchanged curb. Dock 9 remains on its original vestibule until a
separate stock-room variant is independently composed and tested.
