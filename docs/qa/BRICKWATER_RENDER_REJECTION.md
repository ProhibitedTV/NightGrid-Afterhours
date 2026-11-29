# Brickwater in-scene rejection — 2026-11-29

Evidence: actual running game screenshots, software Mesa OpenGL 1024x576, [run 46295502614](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/46295502614), artifact 15323533300, source f982aa3df225b82f05cacdd16c6d023b74524649. All ten frames passed the framebuffer checks, but that is not visual acceptance.

| Slot | Review | Decision |
|---|---|---|
| carton-a | Tilted box-like shell, unsuitable replacement for grounded delivery carton | quarantine; existing authored scanned carton |
| carton-b | Two separate upright objects, not one carton | quarantine; existing authored scanned carton |
| bottle | Multiple pale fragments, not a recognizable bottle | quarantine |
| pipe | Barely visible pale fitting behind awning; identity and mount unverified | quarantine pending unobstructed signed review |
| hose-station | Pale amorphous projection, no recognizable hose/coupling | quarantine |
| drill | Disconnected pieces, no coherent machine on bench | quarantine; remove its candidate-only collider |
| clock | Recognizable clock, provisional pegboard placement | retain for native review |
| drawer | Recognizable cabinet, provisional bench fit; inspect orientation | retain for native review |
| tie-plate (two) | Star-like wall plate; second site overlaps sign area visually | retain provisionally; verify sign clearance and masonry anchor |

Normal builds retain four sites (clock, drawer, two plates); six rejected sites are disabled, original bytes preserved. --review-rejected-anubis-props explicitly restores all ten for diagnostics only. --no-anubis-props still disables all candidates. No commercial or native RTX acceptance asserted. Reuse verified warehouse alternates first; do not regenerate acceptable assets or publish rejected candidates. Earlier ten-site smoke success measured presence and bounds, not visual quality.
