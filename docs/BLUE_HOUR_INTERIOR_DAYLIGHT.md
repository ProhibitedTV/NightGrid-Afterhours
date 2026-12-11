# Blue Hour daylight shadow experiment

At noon, a striped, nearly white patch crossed the rear rug and floor in the
Blue Hour sound-desk preview. This is overhead sunlight through the visible
but non-shadow-casting room kit, not a bulb or a change in window tint.
The same lighting and camera with one bounded local ceiling shadow proxy
remove the hard stripe while retaining the warm practical at dusk.

`--blue-hour-interior-daylight` is a separate preview switch. Only the
existing rear ceiling receives one static shadow-only mesh; it is co-located
with the visible ceiling, hidden in the color pass, and has no light,
collision, GI, runtime tick or extra surface material. No sun, exposure,
glass, room geometry, entrance, light budget, or save change. This adds one
potential caster in the shadow pass, so native RTX 3060 timing is still a gate.

To reproduce, use an isolated Godot 4.8 profile and set `BLUE_HOUR_DESK_OUT` to
an absolute folder. Run the following with and without the final user argument:

```text
godot --path . --audio-driver Dummy --resolution 1152x648 --script res://tools/capture_blue_hour_sound_desk.gd -- --blue-hour-public-room --blue-hour-sound-desk --blue-hour-interior-daylight
godot --headless --path . --script res://tests/central_blue_hour_public_room_smoke.gd -- --blue-hour-public-room --blue-hour-sound-desk --blue-hour-interior-daylight
```

In the paired Godot 4.8 Software OpenGL captures, noon mean RGB in the right
floor ROI (x 583–802, y 436–586, original 1152×648 threshold frames) fell
from 150.1 to 95.4 in the actual image. Dusk's same region stayed 53.6.
Dusk approach changed by 0.001 averaged intensity in
the matched approach frame, and the mean RGB difference across the dusk desk
frame rounded to zero. These are raster observations, not RTX performance.

Check native at noon, dusk and a low sun angle, from both the sidewalk
and the rear turn. The entrance must still take intended daylight. Include
one matched drive-by capture with frame timings before enabling the preview.
