# North Quay collector: continuous standalone surface

The old hero fixture textured a 72 m strip centered on the market. The untextured southern approach around Z −146 still read as a different road. This opt-in finish gives the existing, physically unchanged 164 m collector one world-stationed photo asphalt course. It tapers texture strength through the last 4.5 m at its original terminal conditions rather than imply an open road past barriers. At the ends of the 36 m authored curb modules it adds flush 230 mm concrete edging **on the existing sidewalk surface**, using the material from the authored CC0 curb. The parts neither replace the modeled grates nor add any raised curb, shadow caster, road connection, accessible curb ramp, or vehicle collision. Bare parcel surroundings and not-built junctions remain evident.

```sh
godot --headless --fixed-fps 60 --script res://tools/qa/quay_collector_graybox.gd -- \
  --walk-test --hero-approach --hero-wayfinding --continuous-approach
```

The standalone route's actual concourse/market walk, crossing, and 149 m straight bus-envelope witness must still match the old fixture. Godot's main scene and production map never load this script.

For matched screenshots, run the same renderer and fixed camera twice:

```sh
godot --script res://tools/qa/quay_collector_graybox.gd -- \
  --hero-approach --hero-wayfinding --capture-transition --capture /tmp/original.png
godot --script res://tools/qa/quay_collector_graybox.gd -- \
  --hero-approach --hero-wayfinding --continuous-approach --capture-transition --capture /tmp/continuous.png
```

`--capture-transition` is the driver eye at Z −145 m, looking through the former discontinuity. `--capture-approach` is a shared pedestrian-height view from Z −105 m. Existing cameras are unmodified. The flag does not enable anything by default, and refuses a launch that omits the hero fixture.

## Sidewalk and shoulder-only A/B

The continuous approach reuses the existing CC0 concrete for the current walk surfaces, with 118 slab panels in a short set of repeatable lengths and close tints. Narrow contraction joints are visual only. Both walks retain their measured dimensions, and the curb ramps keep their original geometry and collision. Four planted pockets use the existing low-LOD grass on the east verge with at least 0.45 m clear to the protected 2.4 m walk. They stay out of both bus bays, the crossing, and building approaches. No furniture piles, new lights, new shadows or physical objects.

At the same `--capture-approach` pose, add `--walkway-reference` for the original white slabs. Keep the `--continuous-approach` flag on **both** sides to hold the pavement constant. The focus is the walk and shoulder; asphalt UV and physics do not change.
