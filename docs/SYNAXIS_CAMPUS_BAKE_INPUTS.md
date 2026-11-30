# Retained campus bake input staging

Run from the existing source checkout after generating a fresh scratch campus candidate:

```cmd
python tools\lighting\automation\prepare_campus.py --campus "%NIGHTGRID_CAMPUS_REVIEW_DIR%" --out "Z:\NightGrid-Afterhours\Models\SynaxisCampusBake-%RANDOM%"
```

This stages the fixed 970 m² shell, source-matched stone finish, 15 runtime fixture poses (including rotation), original core fixture and seven new witness locations in an isolated project. The original production scene and atlas remain untouched. Import the isolated project at 5 cm static lightmap spacing; the existing native editor plugin can bake the staged ground-envelope scene. The general reception run_pilot.ps1 does **not** yet support this profile's independent acceptance capture; do not run it as if it does. Receiver expectation 89 and probe count 14 are staging contracts subject to actual native imported assignment verification. Breakroom furniture and its distinct fixtures are not yet included; this is fixed-envelope indirect lighting input preparation, not a complete production bake or promotion.

## Independent input gate

CI now generates the actual campus GLB, stages the isolated editor project, disables its native bake plugin and imports the real static UV2 receivers. The independent `validate_synaxis_campus.gd` witness verifies receiver inventory, probe count, shell material overrides and authored emission. Run it on an imported isolated project before native baking; add `-- --baked` afterward to require unique directional atlas assignments. A passing headless input gate is not a native bake or a luminance acceptance result.
