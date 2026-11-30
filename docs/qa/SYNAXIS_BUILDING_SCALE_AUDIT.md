# Synaxis opening location — building-wide metric audit

Scope: source geometry and authored transforms at main 504fde0512a35a27281b23f351ef3dc86e3e5dec. Not a native visual survey. All units metres. Keep physical dimensions separate from actor origin, camera FOV and aesthetic massing. References: WBDG lobby space type (vestibule/arrival/access separation); University of Pennsylvania EHRS selecting office furniture (seated work surface sizing). Architectural references inform plausible design, not code certification.

| Zone | Existing evidence | Audit decision |
|---|---|---|
| Street and building | 17 × 20 m footprint, 50.8 m crown, 3.65 m floor spacing | Plausible compact tower, but 340 m² footprint is modest for a major corporate headquarters. Study larger podium rather than rescale whole tower. |
| Arrival | 2.6 m clear front opening; 2.35 m vestibule; 2.6 m security gate | Keep path; canopy #741, public lobby #742, true glazing #743; native sightlines and actual door treatment required. |
| Ground office | 1.08 m legacy desk height, 2.25–2.6 m desks | #744 corrects three workstations; reconcile props/radar; native chair contact and clearances. |
| Ground reception | 3 × .9 m standing-height counter | Distinguish visitor security from employee offboarding; native receptionist reach and monitor review. |
| Breakroom | Imported 3.4 × 1.02 m dining table at .76 m surface; fitted cabinet/counter | Dimensions plausible; verify sink, seat contact, door clearance in native scene. |
| Restrooms | 2.35 × 3.51 m rooms; 1.34 m doors; basin top 1.025 m, .96 m stall doors | Basins high for ordinary washroom and inaccessible stalls; revise basin height and visible hardware/fixtures. Do not claim accessibility certification. |
| Elevator | 3.9 m frontage, paired .635 m leaves, 2.23 m leaf height; authored cabin presentation | Plausible opening, currently staged not a physically traversable lift; inspect transition timing, scale, labels and shaft/service logic. |
| B1 | 20 server racks, .92 × 2.28 m collision rows | Check imported rack physical depth, service aisles and cable tray clearance; IT desk addressed #744. |
| Upper floors | 4 × 28 stations, 1.72 × .78 m worktops, .8475 m top | Reasonable widths but high worktops; lower only with desk accessories, imported rig arm reach and chair height coordinated. |
| Executive | 3.2 m private desk, 4.2 m founder desk, 3.0 m HR desks, .91–1.02 m seated worktop heights | This PR reduces widths to 2.1, 2.8 and 1.9 m respectively and all seated tops to .76 m. Boardroom retains plausible 4.7 × 1.52 m eight-seat table length/width, reduces height to .76 m. Update props, collision and radar extents. Keep seated anchors pending native reach review. |
| Rear parking | Employee stall pitch 3.6 m, 5 m deep; founder coupe collision 2.03 × 1.31 × 4.66 m; Kestrel collision 2.35 × 1.95 × 4.65 m | Generous bays; inspect actual vehicle mesh envelope vs collider and walkways. |
| Player/camera | 1.9 m capsule height, .45 m radius; arrival actor origin y1.15, cinematic cameras y2.35–2.7 | Capsule is a collision envelope, not measured body height. Compare actual imported foot/head datums and contact from native capture. Do not globally rescale. |

Remaining architectural work: double-height podium feasibility must coordinate ceiling/upper slab, level-one desks, partitions, lights, floor visibility, probes, exterior lots and safe boundaries. Middle levels are currently represented by solid tower core, not accessible furnished floors; retain explicit staged express elevator until those floors exist. Native storyboard #739 must review every shot plus normal/skip handoff, frame time separate from stills. Check imported mesh/prop scale, human hand/seat contacts, real doors, texture density, light/exposure and sightlines at RTX 3060 1080p. No claim of AAA/native acceptance until these pass.
