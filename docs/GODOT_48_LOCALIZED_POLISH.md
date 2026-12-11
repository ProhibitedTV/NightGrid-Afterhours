# Godot 4.8 localized polish

## Cubicle terminal

Start the opening, collect the folder, then reopen the cubicle workstation.
Switch between **Inbox**, **Service Desk**, and **Access Records** with a
mouse or controller. One short native theme cue should play per tab activation.
The active tab is disabled; Return and other menus keep their existing cues.
The existing original CityFoley UI tone is reused at a quieter gain and uses
the NightGridUI stem. The SFX slider controls the stem, including full mute;
master volume stays independent.

## Wet-night chase camera (opt-in capture)

The test shot uses the authored Cinder R9, the normal drivetrain and chase
camera, at 21:30 in simulated rain. It only creates two short Trail3D ribbons
in the `--wet-night-chase` capture tool, never in the shipping world or the
usual performance traces. No driving, collision, damage, or persistence rules
change.

Launch the same scene/route twice at 1920×1080 in Godot 4.8 Forward+ with the
same seed, using a new output directory for each run. Use an isolated Godot
user-data directory for capture. Linux example:

```sh
XDG_DATA_HOME=/tmp/nightgrid-chase-user \
NIGHTGRID_ALLEY_CAPTURE_DIR=/tmp/nightgrid-chase-control \
  godot --path . --rendering-method forward_plus --resolution 1920x1080 \
  --fixed-fps 60 --script tools/capture_brickwater_alley.gd -- --wet-night-chase

XDG_DATA_HOME=/tmp/nightgrid-chase-user \
NIGHTGRID_ALLEY_CAPTURE_DIR=/tmp/nightgrid-chase-trails \
  godot --path . --rendering-method forward_plus --resolution 1920x1080 \
  --fixed-fps 60 --script tools/capture_brickwater_alley.gd -- --wet-night-chase --taillight-trails
```

The PNG and JSON record vehicle pose, speed, wetness, renderer adapter and
the two native trail lengths. Review the PNGs for restrained red roll-off
behind the lenses, no detached streak, and no blanket pavement glow. This
fixed-step shot is a visual fixture, **not** a frame-time benchmark; measure
performance separately if considering the effect for ordinary gameplay.

For a nonvisual route check, add `--headless` before `--script` and
`--verify-route-only` after the existing user flags. Preflight uses this
to assert normal driving, rain film, and both authored lens attachments.
It does not produce a screenshot or claim a visible trail.
