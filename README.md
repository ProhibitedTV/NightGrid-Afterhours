# NIGHTGRID: AFTERHOURS

<!-- live-title-gallery:start -->
![NightGrid: Afterhours — live title screen in Brickwater at night](docs/screenshots/title/01-title-night.png)

*Actual in-engine title screen, captured at 1920×1080 on an NVIDIA RTX 3060 using Godot Forward+/Vulkan. Development revision `eb57ed5f72b9`.*

[Dawn](docs/screenshots/title/02-title-dawn.png) · [Daylight](docs/screenshots/title/03-title-day.png) · [Neon fault](docs/screenshots/title/04-title-neon-dip.png) · [Capture provenance](docs/screenshots/title/capture.json)
<!-- live-title-gallery:end -->

**A neon-noir open-world game about starting over in Morrow Bay, a coastal city in 2036.**

Your first shift ends with a firing. After the walkout, the city opens up: take a courier job, catch the M-Line, earn a board at Foundry Commons, or head for the water at North Slip.

[Published Windows playtests](https://github.com/ProhibitedTV/NightGrid-Afterhours/releases) · [Windows development builds](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/workflows/windows-build.yml?query=branch%3Amain) · [Report a bug](https://github.com/ProhibitedTV/NightGrid-Afterhours/issues)

## What you can play

| In the Morrow Bay campaign | What to try |
| --- | --- |
| **Story and work** | Start at Synaxis Omnisystems, then explore eight districts on your own terms. Take courier, taxi, freight and civic jobs or follow The Paper City investigation. |
| **Driving** | Find cars through the street fleet, explore their working cockpits, and let Cinematic Drive cut between wheel-height, chase and roadside cameras. Pull in at Relay for an EV charging time-lapse. |
| **Skating and water** | Clear the Foundry Commons challenges to earn a Switchback skateboard you can ride around the city. At North Slip, swim, catch successive waves, or take out a jet ski, skiff or cabin cruiser. |
| **City life** | Rent a capsule, ride the M-Line or bus, visit shops and bars, or get involved with local crews and see who controls a district. |
| **Music and nightlife** | Tune in to the original NightGrid FM soundtrack, busk, play gigs or try ten playable INSERT COIN arcade cabinets. Pause → Photo/Video Mode gives you a separate set of tools for filming. |

## A city worth getting out of the car for

The campaign connects 98 refitted walk-in storefronts in Morrow Bay to six regional settlements. [Start your first shift](docs/CASCADIA_WINDOWS_PLAYTEST.md) with Mara at Lantern Cup, then carry an order from Moon Noodles to the West Docks. Take the short way through Brickwater under the pipe bridge, duck under the food trellis in Vesper Market, or find a seat out of the rain in North Quay. Those new passages are routes through the playable city, not just backgrounds.

![Four native campaign walks through Morrow Bay’s new service passages](docs/qa/passages/hours.jpg)

[See the four passages in daylight, dusk, night and rain](docs/qa/passages/README.md) · [Watch matched Morrow Bay and Ironhaven drives](docs/CASCADIA_URBAN_2036.md) · [Browse the street fleet](docs/CAMPAIGN_FLEET.md)

Cascadia also has distinct tidal flats around Saltmere and a reworked Morrow Bay–Ironhaven approach. [See the shoreline comparisons](docs/art/cascadia-landscape/README.md#native-comparisons).

## Play the Cascadia campaign on Windows

- **Published playtests:** Start on the [Releases page](https://github.com/ProhibitedTV/NightGrid-Afterhours/releases). These are versioned downloads and can lag behind `main`.
- **Current campaign development build:** Open a successful [Windows workflow run on `main`](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/workflows/windows-build.yml?query=branch%3Amain) and download `nightgrid-afterhours-windows-x64` under **Artifacts**. You may need to sign in. This is a playtest, not a new public release.

Extract the whole archive and keep `NightGrid-Afterhours.exe` beside its `.pck`. Check `BUILD-INFO.txt` for the source commit and `SHA256SUMS.txt` for file verification. Choose **New Game** for the Synaxis opening. Once you reach the streets, drive straight out of Morrow Bay to the six regional destinations. Press **M** for the statewide atlas or **Shift+M** for the local map. The city campaign and regional roads share one save. The arrivals are still early playtest areas. See [Cascadia travel and saves](docs/CASCADIA_ASSEMBLY.md).

| Keyboard | Action |
| --- | --- |
| WASD / mouse | Move, drive and look |
| E or controller Y | Use the nearest door, enter or leave a vehicle, take transit, talk or interact |
| G or controller X | Secondary service or vehicle job |
| F1 or Pause → Find a car | Look up a street-fleet car and mark it on the map |
| V / D-pad left | Switch driver and chase views in a street-fleet vehicle |
| P / M / Tab | Phone / map / journal |
| Esc | Pause |
| B / N (in vehicle) | Radio toggle / next track |

## Development

Built in **Godot 4.8**, using Forward+ / Vulkan. The target is 1080p at 60 FPS on an RTX 3060 12 GB, not a guarantee. The busiest city routes can still stutter. Windows startup checks don’t replace a hands-on playthrough.

[Development guide](docs/DEVELOPMENT.md) · [World bible](docs/WORLD_BIBLE.md) · [Historical RC9 notes](docs/BETA8_RC9.md) · [Older in-engine captures](docs/screenshots/development/GALLERY.md) · [Sky and weather gallery](docs/screenshots/skyboxes/GALLERY.md)

Historical in-engine weather captures: [dawn](docs/screenshots/skyboxes/01-dawn-clear.png) · [afternoon](docs/screenshots/skyboxes/02-afternoon-sunny.png) · [night](docs/screenshots/skyboxes/05-night-clear.png) · [storm](docs/screenshots/skyboxes/08-storm.png).

## License

Official builds are available for personal, noncommercial playtesting under the [Afterhours Playtest License](LICENSE.md). The source is visible, not open source. Third-party materials keep their own licenses.
