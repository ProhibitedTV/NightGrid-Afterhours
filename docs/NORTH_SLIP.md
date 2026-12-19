# North Slip campaign playtest

Use the full Godot 4.8 checkout. The [native comparison and clip](art/north-slip/README.md) pair the integrated PR #848 baseline with the maritime pass. [Rendering and audio notes](HARBOR_WATER_SURFACE.md) describe the surface, fleet, asset sources and limits.

## Route

Start **tools/qa/Play North Slip.cmd** on Windows. The launcher uses its own qa-output/north-slip/Play profile. After the campaign opening, select **Pause → North Slip**. Follow the pin to X 41, Z −232. Cross the footbridge north. At Z −262 turn right, wade down the concrete ramp and swim east, then return west or climb a yellow ladder with G / X.

From south to north the east edge of the pier holds Riptide, Koi, Utility and Lumen. Use E / Y to board or step off at low speed. Use H / LB for recovery. Stand at an empty berth and use G / X to recall its rental.

* Take Riptide at Z −273. Try Space / A in calm water. Paddle with W and turn with A/D or use the left stick. Aim northeast toward (76, −322), then turn toward shore (+Z). Paddle with the moving white shoulder. Press Space / A when CATCH NOW appears.
* Steer across the face. Release to follow the local wave direction. Space / A bails. Reboard with E / Y. Paddle out again toward (114, −340), turn south and take the next suitable face. Hold S or pull back to fall behind. These coordinates are examples inside the surveyed basin, with no markers required.
* For each motor rental use W/S or RT/LT, A/D or left stick, Space / B to brake. Straight throttle from home assists departure east. Manual steering takes over. Return alongside the pier at low speed, then step off. Try disembarking in deep water and reboarding.
* Park, save at Lantern Court and reload. The optional north_slip field stores changed X/Z and yaw by stable ID. Draft and physical clearance are checked on restore. Heave, rider and active wave are transient. Existing engine and spray audio and text prompts remain in use. No new recordings.

## Surface and tests

SlipBasin advances on physics ticks. Wave phase gradients give local direction and speed. Slope includes crossing chop. The existing shared harbor shader uses the same spectrum and clock, with a denser grid near North Slip and no separate crest mesh. The bed is 4 m below mean water and the ramp descends from +0.16 to −4.56 over 20 m. Only this basin has playable soundings. Assembly and Tideway retain their own geography. The original rental GLB and source in tools/art/author_north_slip.py are unchanged.

Run **tools/qa/Play North Slip.cmd verify** for isolated headless checks. The tests stage the street and pier approaches through the regular intro and use game inputs for both rides in one session. For timing use the same isolated Replay profile and run Godot 4.8 with `--path . --rendering-driver vulkan --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script res://tests/slip_profile_smoke.gd`. Two eastbound skiff runs measure frame intervals without fixed FPS.

The 18 December 2026 Windows replay crossed the bridge and ramp, returned to shore, climbed the ladder, missed a sheltered takeoff, caught two waves 38 m apart, carved, bailed and reboarded the same board. Reverse released the second ride after 113 fixed ticks. All four boundary cases, the three motor rentals, hotel save, fresh-process restore and recall passed. See [the regression record](art/north-slip/regression.txt). These are input-driven checks with staged approaches. A manual return-to-berth maneuver from open water and final listening review remain open.

For the matched review, use the following commands in a fully imported checkout. Use separate run names for each revision. The capture script skips the ident and enters the regular campaign title scene. It stages the cameras and approaches, disables VSync, mutes device output and uses isolated user data. The timing case has no fixed render rate. The film case writes 900 numbered JPEG frames at a fixed 60 fps. Keep other GPU jobs idle during measurement.

```powershell
./tools/qa/slip_review.ps1 -Run candidate -Case views
./tools/qa/slip_review.ps1 -Run candidate -Case bridge
./tools/qa/slip_review.ps1 -Run candidate -Case timing
./tools/qa/slip_review.ps1 -Run candidate -Case film
python tools/qa/slip_metrics.py qa-output/north-slip/candidate
ffmpeg -framerate 60 -i qa-output/north-slip/candidate/frame%04d.jpg -frames:v 900 -vf "scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p" -c:v libx264 -crf 21 -preset fast -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart -an qa-output/north-slip/candidate.mp4
```

Keep at least 4 GB free for review after the full import. The capture runs reject a resized window or sub-native 3D scale. For a baseline checkout without these tools, copy the same review script and harness from the candidate into a disposable worktree before measuring.
