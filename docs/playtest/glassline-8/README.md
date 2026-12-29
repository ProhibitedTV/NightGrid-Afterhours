# Glassline crossing and Horizon Commons

Native F10 comparison for #130 and #131. Both runs used Godot 4.8 stable on Windows, Forward+ Vulkan on an RTX 3060 with dummy audio, 1920 × 1080 fullscreen, 65° field of view. Both loaded the playable main scene. The two revisions span many other world changes. This comparison tests the lettering, not general art quality or performance. The two reported defects were reproduced from source, without the original chat image.

| View | v0.1.0-beta.7 (78442f98) | Preview 8 |
| --- | --- | --- |
| 19:40 front | ![Earlier 19-front](beta7-19-front.png) | ![Current 19-front](preview8-19-front.png) |
| 19:40 edge | ![Earlier 19-edge](beta7-19-edge.png) | ![Current 19-edge](preview8-19-edge.png) |
| 19:40 rear | ![Earlier 19-rear](beta7-19-rear.png) | ![Current 19-rear](preview8-19-rear.png) |
| Commons 12:00 front | ![Earlier commons-front](beta7-commons-front.png) | ![Current commons-front](preview8-commons-front.png) |
| Commons 12:00 rear | ![Earlier commons-rear](beta7-commons-rear.png) | ![Current commons-rear](preview8-commons-rear.png) |
| 12:00 front | ![Earlier 12-front](beta7-12-front.png) | ![Current 12-front](preview8-12-front.png) |
| 12:00 edge | ![Earlier 12-edge](beta7-12-edge.png) | ![Current 12-edge](preview8-12-edge.png) |
| 12:00 rear | ![Earlier 12-rear](beta7-12-rear.png) | ![Current 12-rear](preview8-12-rear.png) |
| 22:00 front | ![Earlier 22-front](beta7-22-front.png) | ![Current 22-front](preview8-22-front.png) |
| 22:00 edge | ![Earlier 22-edge](beta7-22-edge.png) | ![Current 22-edge](preview8-22-edge.png) |
| 22:00 rear | ![Earlier 22-rear](beta7-22-rear.png) | ![Current 22-rear](preview8-22-rear.png) |
| After walking past |  | ![Current walk](preview8-walk.png) |
| Return to Glassline |  | ![Current return](preview8-return.png) |

## Findings

* The original `CentralExchangeHero` placed two independent “NIGHTGRID  06” labels at (±10.5, 1.25, −9.8), near the hydrants. The labels rotated to the camera. So did the crossing labels, centered inside the plates. See the 19:40 edge view. These were physical world labels visible with the HUD hidden.
* An earlier change removed the detached text and disabled billboarding. The 78 mm radius post still protruded through a 100 mm thick plate and obscured the lettering. The three plates now touch the street-facing side of each post. The text inherits its panel transform with a 4 mm face offset. The district blade uses 5 mm. The regression checks side, depth, parent geometry, size, contact and count on the actual scene. No HUD prompt, collision or travel surface changed.
* In the older build the reverse of the Commons canopy showed mirrored text above the roof. The current name sits 6 mm off the front fascia. The rear is blank. The live city survey streams all 64 blocks, checks direct street signs and both North Quay faces, and verifies the Commons offset. See the [corridor survey](../corridor-8/README.md) for other fixtures. This route samples the reported defects and does not certify every interior or every camera angle.

## Repeat

Use fresh disposable Windows app data folders for each revision. Copy the same [replay](../../../tools/qa/sign_replay.gd) into the older checkout for the comparison. Set `NIGHTGRID_SIGN_DIR` to a new absolute directory under `qa-output` and run after importing each project.

```text
godot --path . --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --resolution 1920x1080 --fullscreen --script res://tools/qa/sign_replay.gd
```

The script freezes the clock, moves the campaign camera for the three views, walks the character from Z = −7.7 past the post, streams the Commons block, then returns to the crossing. It invokes the game’s F10 capture path and copies the original clean PNGs only. [SHA256SUMS.txt](SHA256SUMS.txt) covers the frames shown here. The game’s local JSON sidecars stay in the test profile.
