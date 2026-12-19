# Citywide surface weather rollout

## Playable streets and regional approaches

The city road network owns one [opaque asphalt material](../shaders/city_road_puddles.gdshader). It serves both existing Morrow Bay drawables, Tideway, the eight Assembly connections and their six destination aprons. The DayNight clock updates it on the same 1/64 steps as tires and glazing. Concrete darkens before developing a sheen and holds some damp color after the sheen disappears. A newly cached pavement material receives the current film immediately.

The grid and curved decks each write the signed cross section to UV2.x during construction. UV2.y fades shoulder and wheel wear at city crossings. The six large turning aprons omit lane wear. A second sampling of the existing [CC0 bitumen scan](../assets/pbr/polyhaven/SOURCE.json) at a rotated, coarser pitch breaks up the 3.5 m repeat. The scan depicts roofing. Its use as road aggregate is provisional. No extra texture, scene copy, reflection camera, light or per-frame geometry is required. The additional UV coordinates, arithmetic, texture sampling and native shader compilation still need matched frame traces.

Sixteen original street stations now collect water along the gutter or wheel ruts, clear of center dashes, solid edge lines and zebra crossings. Two depressions at Central Exchange use the same shader. Their second UV channel encodes a negative radial range from −1 at the core to −2 at the rim. The outside of each patch resolves to the underlying surface. The two batches hide when film falls below the wet threshold. The [eight Central Exchange gutter runs](CENTRAL_EXCHANGE_ORIGINAL_CURB_KIT.md) have a physical 14 mm fall into the drainage channel. Other decks approximate camber through shading. Vehicle physics and collision surfaces stay fixed.

## Validation

Append `-- --cascadia-assembly` to the road network smoke run to check actual road material sharing and UV2 edges on all eight links and six open turning aprons.

Run `tests/photo_road_network_smoke.gd`, `tests/central_road_surface_smoke.gd`, `tests/central_exchange_authored_curbs_smoke.gd` and `tests/hero_intersection_smoke.gd` using Godot 4.8 with an isolated profile. Compare the same 1080p Forward+ views and F8 traces during clear, rain, storm and drying conditions. Inspect the delineator at x=6.65 m, the right gutter at z=−15 m and the shallow pool near (5.97, −34) approaching Central Exchange from the north. Check the curved crossing to Ironhaven and the turn into Port Dispatch for seams, specular shimmer and pop-in. Confirm daytime readability and stable reflections during movement. Local ponding and wet shading do not simulate runoff, occlusion under every shelter, splash events or changes to tire traction.

Porous brick facade materials also share the existing weather clock. They darken moderately and remain matte with retained photographic normal relief, no clearcoat or pooling. Existing and newly streamed cached masonry respond identically; dry weather restores the authored tint. This covers ordinary photo-brick parcels and the Brickwater photo-brick envelopes, not every bespoke hero facade. Native visual inspection remains required.
