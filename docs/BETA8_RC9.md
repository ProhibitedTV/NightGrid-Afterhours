# NightGrid: Afterhours — Beta.8 RC9 | Morrow Bay Comes Alive

Windows x64 playtest prerelease; Godot 4.7.2, Forward+/Vulkan. The revised careers-page dialogue from #658 is integrated through #660. This candidate is based on integrated main, not the stale RC9 branch. RC8 remains the rollback; release promotion requires exact current-main CI and the audio gates below.

## Integrated improvements since RC8
- Broader dialogue and generated sound effects, with verified audio provenance and caption fallback. The publisher requires at least 86 verified current-script dialogue takes and all 37 staged effects; Anubis verified 86 dialogue takes before integration; #660 passed offline voice, Windows build and project preflight checks. The publisher independently verifies both counts on the final source. Human listening remains pending.
- Cached pedestrian planning and immutable route mathematics; animation clip availability is cached with invalidation on animation-library changes. No population reduction.
- Bulk vegetation transform uploads with preserved mesh/material grouping, placements and collision; native graphical parity pending.
- Shared bus-stop meshes and materials; all 16 stops retain their geometry and labels.
- Street soundscape query reuse and settled audio update reductions.
- Read-only texture import audit and Godot optimization roadmap; no blanket texture quality reduction.
- Four committed skinned Synaxis staff (Eli, Mika, Nina and Owen) replace their primitive visuals when their rigs load. Headless office regression checks animation, active-floor suspension and fallback suppression; native fitting and distribution review remain pending.
- Actual ten-site Brickwater rendering exposed six failed placements. The ordinary build retains the clock, drawer and two tie plates provisionally; the rejected six payloads are excluded from the Windows export. Existing scanned cartons and gameplay collision remain, with no invisible drill collider. Native orientation and performance remain unverified.
- Hospitality espresso orientation is corrected; unresolved grinder and tap geometry are held behind dimensioned shared stand-ins pending art review.
- Live Brickwater title screen with a visual day/night cycle, optional Forward+ mist and reduced motion. Exact PR CI passed; native presentation and restoration checks remain required.
- Fourteen original coastal botanical meshes, seven species with paired LODs, are available with `-- --botanical-bank`; exact-head CI passed including grounding, coverage and unchanged street collision. Native visual/performance comparison remains required before default enablement.
- Fixed Synaxis arrival surveillance insert and isolated Art Department lighting experiment/failure handling; no rejected bake promoted.
- Private creator character-bank staging and opt-in twelve-model streets are integrated. All four exact-head CI workflows passed. The locally staged 24 GLBs are deliberately absent from public Windows exports; existing public character visuals remain default. Explicit private-only packaging and rig/manifest verification are available on Anubis, pending real staged-bank and delivered-package testing.
- The private bank now also supports generic standing business hosts and dispatch operators; seated café fit review and independent delivery verification are available as creator QA tools. None of the locally staged private rigs is part of the public build.
- Existing Synaxis, driving, transit, arcade, music, city and phone systems remain available. Unmerged creator art, experimental DLC and neural worker experiments are not implied to be included.

## Native acceptance
Use a fresh extracted bundle, keep EXE/PCK together, verify BUILD-INFO and SHA256SUMS, back up saves. Run the included PLAYTEST-GUIDE.md and report build SHA. Start with 1080p Forward+/Vulkan on RTX 3060 12GB, same render profile and driver as baseline. Do not interrupt Anubis production to benchmark.
- Cold then warm matched driving route Southworks → Central Exchange → Vesper Market → Brickwater → West Docks, same time/weather, F8 traces and F10 matched evidence; record p50/p95/p99/max and counts over 16.67/33.3/50 ms. Compare to exact previous accepted build; no FPS claims based on headless CI.
- Check all transit stop signs, board/alight, street plant positions and trunk collision; repeat with spatial flora opt-in separately, keeping other settings fixed.
- Walk with and without living streets pilot; inspect idle/walk transitions, interactions, musician/gaze and office poses.
- Play Synaxis through exit and QuotaDrop; verify corrected spoken line, subtitles, cue cancellation and physical door sound placement. Listen to city ambience, rail/bus and footsteps. Check saves with disposable profiles.
- Capture real GPU/CPU timing and VRAM with available native profiling; do not mistake frame callback intervals for GPU time.

## Release contract
Exact current-main successful Project preflight, Windows artifact build and delivered Windows startup smoke, current-script voice verification >=86, staged SFX verification ==37, immutable release tag and checksummed actual tested artifact. Publication is manual only, with explicit native acceptance and distribution approval inputs. The private publisher continues to refuse a public repository. The separate public RC9 workflow requires an exact successful ordinary Windows artifact, successful public PCK isolation verification (no private bank, private cast or six rejected prop binaries), current main, and explicit public rights approval. Neither workflow automatically publishes. Use the exact tested Actions artifact for authorized local playtesting; do not upload private creator packages. Native acceptance remains unverified until evidence is supplied. This draft is not a release or commercial clearance.
