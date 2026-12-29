# Morrow Bay fixed layout

The game reads the immutable constants in `scripts/world_plan.gd`. Edit
`PARCEL_CODES` by block and west/east slot. Its values reference the existing
core and outer profiles. Landmark pairs reserve their cells for the named
landmark and never emit regular lots. The diagnostic variant counters do
not select buildings. Gameplay never rewrites a manifest.

The surveyed join is [atlas-v1.json](atlas-v1.json), schema 1, layout
`morrow-bay`, revision 2. A block is a 58 m square in Godot's right-handed
system. The origin is the central road intersection. +X goes east, +Y up
and +Z south. The cell with northwest corner (58i, 0, 58j) has key
`i,j`. Its front-facing parcels look north, with centers 10.5 m west
or east of the block center. Both render and collision builders use the
same center plus half depth behind the public frontage plane. Dimensions
are width, height, depth. Collision records are world center and full size.
Room shapes and door swing remain under their scene owners.

- Parcel `i,j:slot` joins the profile, collision boxes, hinge, portal,
  business IDs and authored family. For example, `-2,1:0` includes the
  workshop. Its alley scene is at (-87, 0, 87). The neighboring
  background block `-3,1` uses the same slot rules.
- North, east, south and west edges join adjacent blocks by shared street
  IDs. These give immediate visible neighbors, including across district
  boundaries. Streaming may additionally retain distant silhouettes.
  Sidewalk IDs use the same four indices in their own table. Candidate
  segments still require live clearance. M-Line IDs join platforms with
  their street entrances.
- The parcel owner script stages the model or shared family. CityDetails
  retains near collision before decoration. Family budgets describe LOD
  targets. The asset owner controls actual mesh transitions. See
  [scene-sources.json](scene-sources.json) for principal resource paths,
  SHA-256 and source records. Project terms are in LICENSE.md. The
  referenced source records govern third-party components separately.
  This inventory does not grant commercial redistribution rights.

Run the headless Godot survey and `python tools/qa/check_city_survey.py --live`
as in preflight, then `python tools/qa/check_layout.py`. The latter checks the
profile join, the source inventory and SHA-256 of the sorted compact JSON of
the five spatial tables, layout and revision. Pure script edits require
resurvey and source fingerprint review. Intentional geometry changes require a
reviewed revision, matching live atlas, digest and save policy. Use
`check_layout.inventory` offline to review model changes against the source
records. Neither check writes the reviewed files.
