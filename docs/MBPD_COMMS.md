# MBPD communications and station refinement
MBPD uses familiar public radio vocabulary adapted for the fictional city: 10-4 (acknowledgment), 10-8 (in service), Code 4 (no additional assistance needed), and brief plain-English incident dialogue. Reference: [City of Tucson public Radio Signal Codes](https://www.tucsonaz.gov/Departments/Police/Radio-Codes). Definitions vary by agency; this is a game-specific selection of routine terms. Dispatch and unit acknowledgments derive from live event sequences, not fabricated reports or real transmissions. Single non-overlapping receiver on WorldSFX, maximum six queued messages, repeat deduplication, caption generated from the same dialogue source as speech, plus bracketed event metadata (not synthesized), and short closure tail. The player hears the channel while wanted or visiting a precinct; no network requests, microphones or real radio access. Local builds without optional generated speech assets fall back to a UI chirp and caption. CI and Windows beta/export generate twelve actual spoken WAV clips using offline eSpeak NG and original radio filtering; no redistribution of recorded voices. For a local full-voice build install espeak-ng and run python3 tools/generate_mbpd_radio.py before Godot import. Original frontage canopy, metal/concrete/PBR details, duty staff with existing idle animation, and live dispatch board in both station rooms. Existing addresses, collisions, room streaming and fleet budget retained. Native audio intelligibility and art review pending. Future: professional voice pack, authored glTF architecture, garage/depot models.

## MBPD service-status vocabulary

| Code | MBPD meaning | Event |
|---|---|---|
| 10-4 | Acknowledged | Unit assignment acknowledgment |
| 10-17 | En route | Same acknowledgment, following assignment |
| 10-19 | Returning to station | Healthy cruiser released to its registered station |
| 10-7 | Out of service | Cruiser retired because of damage or missing station |
| 10-8 | Back in service | Return completed, fleet slot available |
| Code 4 | No more assistance required | Incident closed |

Routine vocabulary references: [Phoenix PD numerical/alphabetical radio codes, March 17 2026](https://www.phoenix.gov/content/dam/phoenix/policesite/mediaassets/Radio%20Codes%20Numerical%20Alphabetical.pdf) (10-17 and 10-7), and [Fountain Valley PD RSVP policies, 2026, p. 15](https://www.fountainvalley.gov/DocumentCenter/View/23968/RSVP-POLICIES-AND-PROCEDURES-2026pdf) (10-19). MBPD is a fictional local codebook; definitions differ across agencies. The damaged unit event never creates a return or arrival announcement. No dispatch routing or wanted-level behavior is changed.

## Queue closure behavior
Code 4 takes priority over queued radio traffic after the currently playing clip. Pending report/assignment/acknowledgment/contact/search lines are discarded when the incident closes, and release bursts cannot evict the pending closure. The receiver drains closing traffic for up to 20 seconds outside a station, then goes quiet; unrelated later availability is not guaranteed to be audible. No change to pursuit logic, heat, or station capacity.

## Independent civic service ledger (phase 3A)
The world owns `ambient_civic` (`scripts/ambient_civic_ledger.gd`), separate from wanted and player dispatch. Every 20 naturally elapsed game minutes a seeded fictional service request is created at an authored civic site's street-side staging point, assigned to the nearest registered station by road distance at initialization. An abstract case is queued for five minutes, active until minute 18, then resolved; at most two recent cases are retained for 40 minutes. These are simulated administrative states, not claims that a visible officer has reached a location. The public board shows the count of outstanding civic cases. `catalog()` returns defensive copies of ID, kind, state, site/station IDs, district, point and creation minute; `open_count()` returns non-resolved cases. #80 must add physical assignment/arrival and completion semantics before treating this as a vehicle task; #81 adds matching dialogue only after these events exist. No player heat, real radio, response-unit allocation or fabricated player witnesses. The optional v1 save field stores elapsed minute/fraction; seed and authored sites reconstruct cases. Old/invalid optional fields reset the ledger. Natural fixed-tick time stops with the day clock; manual debug clock jumps do not fast-forward cases. Changing the authored site catalog in future releases can change reconstructed locations. Native validation pending.

## Civic request notices (first part of #81)
Inside headquarters, or the precinct responsible for a current civic request, the existing receiver can announce a motorist assistance, traffic service or public service request on file. The caption includes the actual case ID, district and station; it does not assert a physical unit arrival or resolved scene. No routine notice while player heat/closing traffic is active or the day clock is paused. One notice per retained case per loaded session, only when the receiver is otherwise idle; no extra simultaneous audio voices. On reload the notice may replay once. Outside station rooms the existing wanted receiver behavior is unchanged. Physical patrol acknowledgments, localized exterior radio, accessible dedicated audio controls and native review remain #80/#81 work.

## Physical civic patrol service (#80)

An active administrative request can claim one existing routine cruiser in the same jurisdiction while player heat is zero. The scene-independent task has a 100-second travel deadline and requires six continuous seconds of service. Administrative expiry and the physical task have separate clocks. The station board reports them separately. Reload cancels any in-flight task and retains recent handled IDs to prevent duplicate assignment.

The service point is on the south side of the street at each registered address. When the direct route would end on the opposite side, the planner routes via the preceding intersection at assignment. The normal driving policy still controls lanes, signals, speed and clearance. Service requires the lane endpoint, a distance within two metres of the requested curb and a speed at or below one metre per second. A blocked unit waits or times out. Release clears the hold and restores routine driving. Player dispatch uses its own fleet.

### Reproduction

Run Godot 4.8 with a disposable profile and `--headless --fixed-fps 60 --audio-driver Dummy --path . --script res://tests/patrol_arrival_smoke.gd`. For the Windows trace, omit `--headless`, use Forward+ Vulkan, set `NIGHTGRID_PATROL_CAPTURE` to an absolute output directory and append `-- --connected-campaign`.

The test selects a real Eastside Fire 4 call and stages a parked car there. It lets the cruiser drive from its ordinary starting position, observes a signal stop, waits two seconds after the unit stops behind the obstruction, then moves only the parked fixture back to its original spot. It checks the actual dwell, release, return movement, maximum step, damage and dispatch budget. The clock driving new requests is isolated during the run. The separate service test checks final lane alignment from four approaches to every registered curb.

The Windows RTX 3060 trace recorded a 6.63 m gap while waiting and 1.28 m at service entry. This covers one physical route. Citywide driving, exterior radio and optional road restrictions have separate tickets under #83, #81 and #87.
