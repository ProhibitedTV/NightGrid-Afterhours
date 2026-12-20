# Street crews and turf in Cascadia

The ordinary Morrow Bay campaign starts unaligned. Crew work is optional. Nothing in the chapter, courier route, civic services, homes or venues requires a pledge. The Cascadia Assembly driving preview retains its separate saves and population.

## First playtest

1. Start **New Game** from the studio title, complete Synaxis and enter the city. Press **M** or controller Back. Click a colored crew mark or use the D-pad and A to pin it. The atlas lists relationships and hangouts beside the map. Five unshaded districts remain neutral.
2. Visit the east sidewalk of Freight Control in West Docks. Look for the orange wave at **Whistle Steps**. On foot with equipment holstered, stand within 3 m of the trader and press **G / X**. Use **1 / A** to accept one hot ghost coil. There is no upfront cost. **G / B** closes the conversation.
3. Take the coil to **Velvet Cut**, on the east side of the Ink & Tonic block. Press **G**, then **1** to deliver. Confirm $45 and +2 standing with Breakwater. Alternatively buy a sealed pack of fictional Violet Veil for $20 with **2 / X** and sell at a different corner for $100, +3 standing and police attention. The regular supply wait is 75 seconds of play. Sealed freight occupies one pack slot and cannot be consumed.
4. To stay independent, stop here or keep trading. For an alliance, return to the supplier and select **3 / Y** twice after earning 2 standing. The confirmation chooses one permanent ally for this save. Rivals accept deliveries but stop supplying stock. Rotate the start and delivery pins to join either other crew.
5. Return to a rival's controlled block. In the district within 26 m of the sign, use **Q** to select Vanta P8, aim with RMB and fire with LMB at a crew member. The first hit starts a contest. Leave the 26 m radius to retreat. The rival keeps control. Wait 15 seconds before challenging again. Vehicles, interiors, defeat and the 60-second timeout also end the contest.
6. On the rematch, break the guard and responder's resolve. Look for the surrender labels. Hold within 3.5 m of the sign for five uninterrupted seconds. The trader and lookout flee. The atlas changes immediately on victory. The losing group walks away and the new patrol enters from the ends of the sidewalk. Stay near the middle to see the handover. Holster and check the new trader's name and supplier access.
7. Lose police attention. Use **F5** at Lantern Court's free check-in or the owned capsule desk, then **F9**. Verify the new owner, standing and wallet. Visit Moon Noodles or another civilian venue normally. No debug flags are needed.

## Territory and people

| Crew and insignia | Site and x, z in metres | People and stakes | Allied supply |
| --- | --- | --- | --- |
| Breakwater Union ≋ | Whistle Steps, West Docks, −183.7, −145 | Nessa Venn and laid-off dispatchers move ghost coils for a strike fund. Their former foreman wants a share. Oxide workwear, scarf, boots and dark trousers. | Either shipment in 60 s |
| Glassline Choir ◇ | Velvet Cut, Vesper Market, −9.7, −29 | Ivo Quill's market singers fund their club with Veil. Free shows divide them from the new bookers. Violet tailoring, ink trousers and the shorter agent cut. | Veil in 40 s |
| Switchyard Saints ϟ | Cinder Row, Brickwater, −106.3, 87 | Dara Kett's rail fixers disagree over a co-op or the next hot scrap auction. Green technical jackets, cream tailoring and an older surveyor. West side of Furnace Skewers. | Coils in 35 s |

[Morrow Bay's eight districts](../scripts/world_plan.gd) retain their borders. North Quay, Southworks, Glassline, Afterhours and Horizon Gardens have no crew sites. Regional influence in [the ledger](../scripts/turf_ledger.gd) uses the [seven survey IDs](../tools/asset_refinement/regional_concept.json). Morrow Bay aggregates the current owners of its three staffed districts. Ironhaven starts Union, Ashford Choir and Saltmere Saints. Delta Junction and Silica Valley have competing claims. Redwood Heights is neutral. Those six regions are mapped only for this feature.

The [street owner](../scripts/crew_street.gd) runs under the world's physics tick. A cell index limits admission checks to nearby addresses every 0.2 s. One group enters within 52 m and leaves beyond 65 m. The original 26 m candidate paths encountered obstructions near the ends. The retained 22 m spans use the live incremental support probes and capsule sweep in SidewalkCertification. Feet use the visible sidewalk top at 0.14 m above datum. Only one new skeleton enters per tick, at least 9 m away. Targets use a dedicated weapon layer, the player's two occlusion rays and the existing police witness path. The four extra actors do not consume civilian leases. Their role labels, movement and line-of-sight response communicate intent. The guard holds, the responder closes, and the lookout warns. They never initiate a contest.

The campaign slot adds optional versioned turf data. Older compatible slots default to unaligned with the initial map. GameSession validates the single active cargo against pack contents, standing, cooldowns and legal transfers. The wallet has to accept a debit or credit before cargo changes. Settlement clears the cargo in the same synchronous action. Reload restores wallet, inventory and timers together. An active contest cannot be saved. There is no cash award for taking territory.

## Art and audio sources

- All six public [Blender / MPFB adult residents](../assets/models/nightgrid/residents/SOURCE.md), ages 33–46 by template, retain their imported skeletons, motion, automatic LODs and material maps. The [manifest](../assets/models/nightgrid/residents/manifest.json) records derivative hashes. Crew textile overrides resample the authored fabric using the faction dyes. Civilian materials stay shared and unchanged. The courier and the two armed roles use the same fictional Vanta P8 and Coilbreak R4 models.
- Corner stock reuses the [Poly Haven CC0 delivery cart, carton and crate](BRICKWATER_CC0_INTAKE.md), the shipped [amp and mic stand](../assets/music/provenance.json) and [Anubis spare CRT](../assets/art/anubis/arcade/provenance.json). These are small visual props beside the certified lane. They have no business interaction or independent collision. No new downloads, voices or songs.
- Temporary caption-only coverage follows [Anubis](AUDIO_PRODUCTION_STUDIO.md). The canonical lines and cue IDs live in the crew catalog. On trader interaction, show `crew.union.nessa.shift.01`, `crew.choir.ivo.shows.01` or `crew.relay.dara.scrap.01` once in the exterior dialogue panel, normal conversation priority. Closing or leaving cancels the panel. Trade, pledge, lookout warning, response, surrender, retreat and victory use text feedback only. Player discharge and police response keep the game's existing audio owners. No generated or reviewed speech, localized recordings or new combat sounds are claimed.

## Reproduce the isolated checks

From this worktree in a fresh PowerShell session on Anubis with at least 4.5 GiB free before first import, use the installed 4.8 stable engine. Keep 3 GiB free throughout. Leave other renderers idle for the native pass. The last command opens the game fullscreen.

```powershell
$g = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
$qa = Join-Path $PWD 'qa-output/turf'
$env:APPDATA = Join-Path $qa 'roaming'
$env:LOCALAPPDATA = Join-Path $qa 'local'
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
& $g --headless --path . --import
& $g --headless --audio-driver Dummy --path . --fixed-fps 60 --script res://tests/turf_smoke.gd
& $g --path . --audio-driver Dummy --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tests/turf_smoke.gd
```

The [replay](../tests/turf_smoke.gd) refuses to use a profile outside the turf QA directory. Headless checks use the configured intro handoff, controlled position changes, G and menu inputs, real weapon discharge with scripted aim, a shortened truce, hotel slot save and scene reload. Heat is cleared for the hotel fixture. The native pass presses New Game and confirms the Synaxis scene, skips office traversal and dialogue, then exercises all three streets, Veil purchase and sale, the alliance and a takeover. The native stills stay local. These checks do not certify a manual walk from the prologue, gamepad combat feel, return-fire animation quality, live audio, long play, Linux CI or a packaged Windows build.

## Anubis observations

Windows, Godot 4.8 stable 6b1d9928d, RTX 3060 driver 621.47, fullscreen 1920×1080 Forward+ Vulkan, fresh profile defaults, seed 834726. Peak crew count was four. The final replay measured three 180-frame windows at Whistle Steps, with 90 physics ticks of settling before each. The control temporarily detaches the crew owner and clears its group within the test. Traffic, clock and other simulation continue. Values are wall intervals in milliseconds.

| Window | Crew | p50 | p95 | p99 |
| --- | ---: | ---: | ---: | ---: |
| Arrival | 4 | 16.595 | 18.413 | 19.462 |
| Same street without group | 0 | 16.648 | 18.157 | 19.551 |
| Return | 4 | 16.642 | 18.194 | 19.413 |

All three p95s missed 16.67 ms. A previous 180-frame arrival observed 102.532 ms at p99. The short repeats do not attribute that spike or prove sustained 60 FPS. These windows exclude screenshots and do not measure cold streaming or combat load.

Both turf runs completed with zero reported errors. Headless verified all three alliances, no-alliance trade, duplicate settlement protection, withdrawal and rematch, control change, restored trader, legacy state and Moon Noodles access. Native verified $75 → $55 → $155, police heat, the Union pledge and Vesper Market turnover. Local evidence includes `qa-output/turf/verified.log`, `turf.log`, `atlas.jpg`, `atlas_after.jpg`, `trader.jpg`, `choir.jpg`, `relay.jpg`, `hold.jpg` and `takeover.jpg`.

Existing Godot checks passed for atomic save, legacy save boot, resident cast, living streets, street routes, venues, wanted, combat, courier, menu/gamepad and playtest geometry. The resident asset and overhead audit Python checks also passed. Remaining visual limitations include repeated jacket cuts, sparse sidewalk dressing, HUD-based marks and shared idle/walk reactions in place of dedicated crew combat animations.
