# North Slip campaign playtest

This local wave pass builds on Cascadia preview 2 at 950ee3b8, including main bb780da6, Relay, North Slip and Daylight. Use a complete checkout with Godot 4.8 imports. The isolated development checkout used sparse checkout to conserve disk. Restore it with `git -c safe.directory=C:/Users/RhythmicCarnage/.codex/worktrees/d692/NightGrid-Afterhours sparse-checkout disable` only after freeing space.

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

December 18 development evidence on Windows Godot 4.8, before the final stall adjustment

* Field test observed 6 and 7 takeoff windows over 30 seconds. Surface height ranged from −1.187 to +0.393 m.
* Headless campaign crossed the bridge, waded, swam out and back and climbed the ladder. It caught at (77.67, −307.11), carved, bailed, reboarded and caught again at (115.76, −326.65). Reverse did not release the second ride within 140 ticks. The subsequent stall change still needs replay.
* The powered fleet maneuver and hotel save passed with zero reported contacts. The reduced checkout initially lacked a creator prop buffer. Full docking, restore, boundary and unrelated regression runs remain pending.
* The attempted Vulkan baseline failed during asset loading. No visual, motion, export or performance acceptance. Repeat after restoring disk space and full imports.
