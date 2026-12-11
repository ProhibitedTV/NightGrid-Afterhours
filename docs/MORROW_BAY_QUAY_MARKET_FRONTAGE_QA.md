# North Quay market frontage: the original place, not an alternate street

This opt-in actual-Main fixture starts on the present east footway. It follows the surveyed crossing at Z −195.30 to the west sidewalk, the existing market opening and center aisle at Z −203, and exits at X −45.4 on the opposite open side. It then returns by the same entrances. No closed facade is represented as a door. Real pavilion, stock, traffic, road and surface collision are retained; the original open-sided stalls are never replaced or hidden.

The only visual treatment is a restrained concrete approach strip and aisle joint rhythm using the **original** sidewalk PBR material. They meet on the existing visual slab; no raised trim, poured ramp collision, custom crosswalk on the active road, relocated footer, new shadows, light sources, or changed stop information are introduced. The lower apron remains held: it still needs a longer physically supported shoulder and drainage design. The production road/signal/renderer defaults and saves aren't touched.

In imported source with Godot 4.8, use a disposable profile:

```sh
qa="$(mktemp -d /tmp/quay-placement-audit.XXXXXX)"
export XDG_DATA_HOME="$qa" XDG_CONFIG_HOME="$qa"
godot --headless --path . --fixed-fps 60 --script res://tools/qa/quay_market_frontage_qa.gd -- --verify
godot --path . --script res://tools/qa/quay_market_frontage_qa.gd -- --walk
godot --path . --script res://tools/qa/quay_market_frontage_qa.gd -- --capture "$qa/finished.png"
godot --path . --script res://tools/qa/quay_market_frontage_qa.gd -- --baseline --capture "$qa/control.png"
```

On Windows set APPDATA to a temporary directory whose name includes `quay-placement-audit` before invoking Godot; the script rejects normal profile paths. Use WASD to follow the eight real landmarks; ESC closes the disposably staged scene. This is a local guided walk, not a shipped mission. The fixed 67° capture cameras match at 12:30 for comparison. Native visual inspection is an additional review, not implied by headless success.

The native-engine proof verifies three actual-world legs with a 2.4 m-wide static clearance envelope, then uses actual production player input the full round trip; the initial 1.2 m approach to the datum separates idle spawn settling from travel. First cloud run measured 158 sections, 474 support rays and eight grounded legs (1,046 input-driven frames), with no static obstacle, support miss or travel height variation. Dynamic pedestrian/vehicle timing, headlight sight distance and accessible gradients for an eventual modified roadway remain distinct release gates. The photos and this script don't enable new traffic.
