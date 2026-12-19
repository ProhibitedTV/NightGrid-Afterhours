# Cascadia native camera survey

Use the same [driver](urban_review.gd) against both imported projects. Its Windows launcher isolates settings and saves under `qa-output/urban/<run>/<area>/<mode>` and refuses to reuse an existing result. The campaign and the regional Assembly are separate launches through the project intro scene. The driver skips the ident and title, stages actors at the inspection points and hides the interface. It does not play the Synaxis tutorial. No new music or speech is recorded.

## Baseline review

These are observations from selected 1920×1080 Godot 4.8 Forward+/Vulkan frames on the RTX 3060 at `8787df3c90aaa5053390359771acb676aa640534`. Each row names a specific baseline file stem. The survey samples all fourteen areas. It does not verify every parcel.

| Native frame | Existing detail to protect | Defect to check in the candidate |
| --- | --- | --- |
| brickwater-day | Second Signal brick courses and real door | Flat cream panes, blank shop windows, oversized crates |
| glassline-interior | Helix Espresso service machine and cups | Lone island against a bare wall, oversized floor seams, little contact shadow |
| vesper-market-day | Threadline and its street vendor | Bare stall, planted boxes in a rigid row, dark display bays |
| north-quay-day | Quay Standard workwear entrance | Floating balcony rail and unarticulated windows |
| west-docks-day | Nine Logistics entrance | Twin flat shutters obscure most of the sign, horizontal strips cross windows |
| afterhours-night | Nocturne and the vending terminal | Pink band cuts through upper panes, bright white rectangles lack interior depth |
| horizon-gardens-skyline | Elevated line beside the pavilion | Repeated rooftop blocks and heavy haze obscure silhouettes |
| southworks-day | Municipal Works address | Center pipe bisects door and business name |
| exchange-curb-wet | Drain beside the arterial and elevated station | Abrupt rectangular change in road finish near grate and lane stripe |
| ironhaven-day | Port Dispatch opening and road connection | Empty apron and weak transition from shop to grassy slope |
| silica-valley-day | Night Clinic with Lab 04 and Data Works | Three nearly identical retail displays fail to convey medical and laboratory use |
| redwood-heights-walk | Recessed porches, tree guards and hills | Harsh white transoms, repeated stock, abrupt pavement edge at the barrier |
| ashford-dusk | Reader seating, canopy trees and moving resident | Campus Books repeats neighboring display goods, bright glazing loses detail |
| saltmere-wet | Two market canopies and continuous pavement | Same upper window pattern across adjacent buildings, road reads as undifferentiated gray |
| delta-junction-skyline | Connected square and terrain | Twin residential-looking halls with repeated rooftop units, little evidence of freight work |

## Reproduction

Check GPU availability and free space. Use a clean, pinned baseline and a separate candidate worktree. Pass an explicit revision or a clearly qualified build identifier for an archive or working copy that differs from its HEAD. Paths in the example are relative to the candidate project. Use fresh run names for another pair.

```powershell
./tools/qa/urban_review.ps1 -Project builds/baseline -Revision 8787df3c90aaa5053390359771acb676aa640534 -Run before -Mode views
./tools/qa/urban_review.ps1 -Run after -Mode views
py -3.11 tools/qa/urban_compare.py qa-output/urban/before qa-output/urban/after --html qa-output/urban/index.html
./tools/qa/urban_review.ps1 -Project builds/baseline -Revision 8787df3c90aaa5053390359771acb676aa640534 -Run before -Mode timing
./tools/qa/urban_review.ps1 -Run after -Mode timing
py -3.11 tools/qa/urban_compare.py qa-output/urban/before qa-output/urban/after --mode timing
./tools/qa/urban_review.ps1 -Run after -Mode film
py -3.11 tests/test_urban_compare.py
```

Use `-Area campaign` or `-Area regional` to scope a replay. Pass the corresponding `--area` to the comparison script. The optional HTML viewer reads each original JPEG locally from the paired folders. Keep those paths intact.

* **Views** use fixed 60 Hz, a 56° lens and JPEG quality 0.95. Each area has a matching daytime, dusk, night and wet street composition, detail, walking height, driver height and elevated frame. The ninth view shows an occupied walk-in lobby in Morrow Bay or an **exterior display** in the Assembly. No regional room is implied. Four extra frames cover Central Exchange. The camera is independent of the player for stills. Traffic and pedestrians may move. Review the image coverage even when all camera records match.
* **Timing** uses two uncapped laps under rain with the normal chase camera, steering held straight and accelerator input near 15 m/s. The campaign runs north from z=91 to z=−36 through Central Exchange. The regional approach runs east from 88 m west of Ironhaven to 10 m east of the crossing. Staging and the normal film ramp precede sampling. These are short first and repeat traversals. Treat lost focus, collisions and external render load as confounders. Keep the raw recorder trace for stream stages and loads. The viewport CPU and GPU times can overlap. The engine memory counters exclude some OS and driver allocations. The ready interval measures scene handoff after engine startup.
* **Film** writes `frame%04d.jpg` at fixed 30 fps with JPEG quality 0.93. Check continuity and streaming in motion. Only timing mode excludes readbacks and fixed stepping.
