# Blue Hour counter edge review

`--blue-hour-counter-edge` replaces the sound desk's existing walnut top,
not the collision, hardware, substrate wall, or any other fixture.
It needs `--blue-hour-public-room --blue-hour-sound-desk`. The current
lighting can be held constant with the optional `--blue-hour-interior-daylight`
switch in both captures.

One beveled surface takes the exact place and dimensions of the square box.
A 7 mm rolled front edge catches grazing light; the continuous scan coordinates
follow the roll instead of using box-strip UVs. Finish variation is deliberately
limited to the actual standing hand-contact region beside the service docket,
not repeated scratches. Reuses the existing CC0 walnut atlas and source
credits. No new file texture, generated shader noise, shadow caster, collision,
physics logic, runtime light, or save state. The visual cap is one material
surface, kept separate from the rest of the counter for its scan and normals.

```text
godot --headless --path . --script res://tests/blue_hour_counter_edge_mesh_smoke.gd
godot --headless --path . --script res://tests/central_blue_hour_public_room_smoke.gd -- --blue-hour-public-room --blue-hour-sound-desk --blue-hour-interior-daylight --blue-hour-counter-edge
godot --path . --audio-driver Dummy --resolution 1152x648 --script res://tools/capture_blue_hour_sound_desk.gd -- --blue-hour-public-room --blue-hour-sound-desk --blue-hour-interior-daylight --blue-hour-counter-edge
```

Set `BLUE_HOUR_DESK_OUT` to an absolute directory, run the capture twice
with and without the final argument, and compare approach and close desk
at both hours. This refines one piece of furniture. It does not claim to
resolve the rest of the room's stylization or present an AAA finish.
