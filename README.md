# NIGHTGRID: AFTERHOURS

<!-- live-title-gallery:start -->
![NightGrid: Afterhours — live title screen in Brickwater at night](docs/screenshots/title/01-title-night.png)

*Actual in-engine title screen, captured at 1920×1080 on an NVIDIA RTX 3060 using Godot Forward+/Vulkan. Development revision `eb57ed5f72b9`.*

[Dawn](docs/screenshots/title/02-title-dawn.png) · [Daylight](docs/screenshots/title/03-title-day.png) · [Neon fault](docs/screenshots/title/04-title-neon-dip.png) · [Capture provenance](docs/screenshots/title/capture.json)
<!-- live-title-gallery:end -->

*Native development preview from the review branch, not the current public release. Vehicle reflection refinement and mist performance validation are still in progress.*

**A neon-noir open-world game about starting over in Morrow Bay, a coastal city in 2036.**

Lose the corporate badge. Find a place to live. Make a living on your own terms.

[Download the latest public playtest](https://github.com/ProhibitedTV/NightGrid-Afterhours/releases) · [Windows development builds](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/workflows/windows-build.yml) · [Report a bug](https://github.com/ProhibitedTV/NightGrid-Afterhours/issues)

## Your night. Your city.

The title screen is a window into the actual game world: a late-night street in Brickwater, a Cinder R9 parked under the neon, and a city that changes from dusk to dawn. No pre-rendered menu backdrop. Explore the same alley when you start playing.

## Life in Morrow Bay

Begin at Synaxis Omnisystems, unravel the events behind your dismissal and build a new life among the city's eight districts. Explore independently, earn money, meet people and discover a city that changes after dark.

- **Story and work:** Chapter One, courier jobs, civic service calls and The Paper City investigation.
- **City life:** rent a capsule, buy vehicles and clothes, visit cafés, bars and shops, or take the M-Line and buses.
- **Driving:** explore the city, compete in timed driving challenges and deal with traffic, vehicle damage and police heat.
- **Music and entertainment:** original NightGrid FM, busking, bands, live gigs and ten playable INSERT COIN arcade cabinets.
- **Atmosphere:** day/night and weather cycles, authored neighborhoods, an in-engine title scene and increasingly detailed imported art.

| Brickwater | Night Shift Repairs |
|:--:|:--:|
| ![Brickwater alley](docs/screenshots/beta8-rc1/brickwater-alley-at-night.png) | ![Workshop](docs/screenshots/beta8-rc1/night-shift-repairs.png) |
| **M-Line** | **Southworks** |
| ![M-Line platform](docs/screenshots/beta8-rc1/east-gardens-m-line.png) | ![Southworks driving](docs/screenshots/beta8-rc1/southworks-at-night.png) |

*Historical native Windows captures from Beta.8 RC1; the current game continues to evolve.*

[Native gameplay gallery](docs/screenshots/development/GALLERY.md) · [November 29 development gallery](docs/screenshots/anubis-20261129/GALLERY.md) · [Full sky and weather gallery](docs/screenshots/skyboxes/GALLERY.md)

![Golden hour over Brickwater — actual Godot game capture](docs/screenshots/skyboxes/04-evening-golden.png)

Weather captures: [dawn](docs/screenshots/skyboxes/01-dawn-clear.png) · [afternoon](docs/screenshots/skyboxes/02-afternoon-sunny.png) · [night](docs/screenshots/skyboxes/05-night-clear.png) · [storm](docs/screenshots/skyboxes/08-storm.png).

## What's new in RC9 development — November 29

- **Living title screen:** the actual playable Brickwater alley, a parked Cinder R9, a changing visual clock, subtle neon faults and cleaner cinematic navigation, including reduced-motion support.
- **More detailed Morrow Bay:** continued integration of authored city art, vegetation, interiors and rigged characters; experimental and creator-only assets remain isolated from public builds.
- **Rendering efficiency:** vehicle ground-contact shadows, neon materials, day/night lighting and the pooled street/storefront lights now avoid redundant renderer updates. These changes preserve the existing visual settings and light budget; native frame-time gains have not yet been measured.

The latest title-specific optical refinement, grounded alley props and shared drifting volumetric mist are CI-tested candidates, not merged features. The first native preview is shown above; revised optics and mist performance review remain pending. [RC9 development notes](docs/BETA8_RC9.md) · [Open development PRs](https://github.com/ProhibitedTV/NightGrid-Afterhours/pulls)

## Play the game

The latest published playtest is **[Beta.8 RC8 — Voices of Morrow Bay](https://github.com/ProhibitedTV/NightGrid-Afterhours/releases/tag/v0.1.0-beta.8-rc.8)**. The development branch is preparing **Beta.8 RC9**, with city art, dialogue and sound, animation, streaming, vegetation, title screen and character integration improvements. Private creator-only character assets are not included in ordinary Windows builds.

1. Download a [published Windows x64 release](https://github.com/ProhibitedTV/NightGrid-Afterhours/releases), or a successful main-branch [Windows Actions artifact](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/workflows/windows-build.yml) for the newest development work.
2. Extract the entire archive, keeping the EXE and PCK together.
3. Check `BUILD-INFO.txt` and `SHA256SUMS.txt`. Back up existing saves and start a New World to experience Chapter One.

| Keyboard | Action |
| --- | --- |
| WASD / mouse | Move, drive and look |
| E / G / H | Vehicle / interact / enter or exit interior |
| F1 or Pause → Find a car | [Street fleet](docs/CAMPAIGN_FLEET.md) in the campaign development build. Select a car and press Enter / A to mark it on the map. |
| V / D-pad left | Driver or chase camera in a street fleet vehicle |
| F | Transit |
| P / M / Tab | Phone / map / journal |
| Esc | Pause |
| B / N (in vehicle) | Radio toggle / next track |
| F7 / F8 / F10 | Diagnostic marker / frame trace / screenshot |

## Development

Built with **Godot 4.8 stable**, Forward+/Vulkan. The target is 1080p at 60 FPS on an RTX 3060 12 GB; this is a target, not a measured guarantee. Afterhours remains a work in progress. Automated builds and tests do not replace native visual, audio and performance review.

[RC9 development notes](docs/BETA8_RC9.md) · [Playtest guide](docs/PLAYTEST_MAIN_ACCEPTANCE.md) · [Development guide](docs/DEVELOPMENT.md) · [World bible](docs/WORLD_BIBLE.md) · [Native playtest tracker](https://github.com/ProhibitedTV/NightGrid-Afterhours/issues/362)

*This repository does not yet have a general public source license. Third-party assets retain their documented licenses; the original NightGrid FM soundtrack is creator-owned.*
