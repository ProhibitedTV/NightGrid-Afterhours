# North Quay: survey the playable city before laying the new road

Load the shipped Main scene, force its twelve production parcels along the candidate to stream in, and query the Godot physics world. No proposed geometry is loaded. The script uses real collision bodies, including the original M-Line pier as an obligatory positive control, and names the bodies hit by each sampled envelope. It refuses a normal user profile.

```sh
audit="$(mktemp -d /tmp/quay-placement-audit.XXXXXX)"
XDG_DATA_HOME="$audit" XDG_CONFIG_HOME="$audit" godot --headless --path . --fixed-fps 60 \
  --script res://tools/qa/quay_live_placement_audit.gd | tee "$audit/native.log"
```

A positive `QUAY_AUDIT_OK` means the **survey ran**, not that the road fits. `QUAY_AUDIT_DATA` includes coordinates and hit paths. For this stage the test gates valid production parcel loading and the pier positive control. The route verdict stays a review decision until a specific segment and envelopes are approved. Two-meter longitudinal samples do not constitute a full swept clearance: the probes ignore moving vehicles and characters, and start 0.20 m above proposed grade. Other routes still need traffic and nav checks, realistic swept turns, terrain/sidewalk surface design and player walk-in/out verification. This survey is not a sight-distance model or a screenshot.

## Preliminary cloud measurements

Read-only survey from the shared imported working tree (not exact-head CI yet), official Godot 4.8. Along the 164 m #826 centerline, 83 candidate sections:

| Envelope | Blocked samples | What it means |
|---|---:|---|
| Full 14 m pavement | 33 | Existing west frontages, signals and trees obstruct its footprint |
| West footway (2.4 m, X −14.4) | 27 | Shipped enterable lots in blocks (−1, −3) and (−1, −2), near Z −76…−102 and −136…−160 |
| East footway (2.4 m, X +8.2) | 6 | Existing signals and trees; near the market the hits are at Z −190 and −222 |
| Straight through-car and bus body envelopes | 0 each | Only the sampled straight movement fits; do not confuse with a complete collector |
| Market link at Z −203 and crossing plane at Z −193 | 0 | The simple head-height pedestrian samples were clear; actual threshold and crossing design still needed |

Sampled ground is the original foundation at Y −0.080 m, 88 mm below the fixture road datum. At Z −245.5 and further north the rays saw no solid surface in the survey range. This is not permission to extend toward water. The rail positive control hit the original M-Line pier and footing; the diagonal remains held.

**Recommended first live candidate: 28 m from Z −192 to −220, not the full 72 m dressed fixture.** It includes the existing market crossing line, the surveyed market approach, and the central part of the proposed feeder stop. Both footway envelopes and the paved cross-section are clear in the sampled window. This window excludes the original mast/tree hits near Z −190 and −222; tie-ins toward those objects still need a deliberate transition, and the full 22 m feeder strip is not an approved operational bus stop. Preserve current traffic and map semantics until native gameplay rehearsal. Keep all shipped enterable lots where they are. The remaining collector needs a variable-width alignment and real rerouting, not a straight cosmetic overlay through businesses.

No changes to production road meshes, scene defaults, save files, routes or parcel identities.
