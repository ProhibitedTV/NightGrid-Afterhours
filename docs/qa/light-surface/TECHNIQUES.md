# Light and surface decisions

The classifications below apply to the current campaign and Assembly. **In use** identifies implemented features. **Improve** identifies partial coverage or a specific defect. **Hold** identifies a poor fit for these receivers or the present budget. Only measured experiments have timing claims. The [paired views and measurements](README.md) cover a limited number of sites.

## Lighting and composition

| Technique | Decision | What drives the decision |
|---|---|---|
| Practical and motivated lighting | In use | Lights sit below actual entrance strips, suspended shades and bench housings. The market pair reuses the copper pendant at the stall ridge. |
| Chiaroscuro | In use | Keep the shutter wall dim against the counter, aiming the task light into the case. Leave gaps between the stall pools. |
| Architectural light spill | In use | A receiver bake distributes light along the shade row. Regional porch spots illuminate the thresholds at the existing diffusers. |
| Indirect bounce | Improve | The field records direct visibility, with a diffuse response modulated by surface colour. Secondary transport is absent. SSIL increased Vesper GPU cost. |
| Contact shadows | Improve | Short hemisphere rays darken grounded equipment and pavement contacts. Characters still rely on the game's existing shadows. No new moving shadow maps. |
| Ambient occlusion | In use | Existing SSAO, packed red channel on photographed concrete, offline pavement AO and eight-ray metal cavity data. |
| Global illumination | Hold | SDFGI remains off. The full-frame SSIL trial moved Vesper night GPU p95 from 8.27 to 9.31 ms on the candidate. This does not measure SDFGI. |
| Lightmap baking | In use | Local static receiver fields separate visibility from dynamic clock and moisture. LightmapGI is confined to an existing Synaxis preview. The streamed exterior and rotating sun do not have one fixed lighting state. |
| Exposure and tone mapping | In use | Preserve the accepted filmic curve and 1.0 exposure. Reduce the glass highlight and task-light specular strength at their sources. |
| Colour temperature | In use | Amber shade and food-counter swatches, a less amber workshop, neutral quay task light and cooler meter glass. These are sRGB approximations, without a calibrated Kelvin measurement. |
| Atmospheric perspective | In use | Retain the clock's existing distance haze. Keep nearby metal, glass and signage visible. |
| Local volumetric scattering | Hold | The title already confines animated mist to Brickwater. No additional fog volume or full-world volumetric pass was justified by the shadowed passages. |
| Reflection probes | Hold | No new capture pass. The reviewed lanes change weather and occupancy and stream out. Unmeasured probe update cost and stale light are risks. |
| Fresnel reflectance | In use | Dielectric glazing plus a grazing-angle weighted ray to the surveyed lamp plane inside pooled wet patches. Off-screen walls and pedestrians still depend on SSR visibility. |
| Compression and release | In use | Compare the enclosed Vesper reverse walk with its two illuminated street stalls. |
| Prospect and refuge | In use | A cool covered quay seat retains a clear view along the passage and toward the street. |
| Vertical layering | Improve | Existing balconies, saddles, conduit and crosses gain local occlusion. The uppermost sidewalls still lack detail. |
| Intimate urban density | In use | Four addresses keep their own roof depth, fixtures, weather exposure and inhabited windows. The path through each stays open. |

## Surface techniques

| Technique | Decision | Implementation and limits |
|---|---|---|
| Physically based rendering | In use | Scanned colour, normal and roughness, dielectric cases, lower-metalness coated steel, zinc and variable water coverage. |
| Photogrammetry-derived materials | In use | Reused Poly Haven scans with existing CC0 records. No new survey or scan capture. |
| Consistent texel density | Improve | Concrete repeats every 2 m and the metal scan every 1.33 m. The fitted case tiles use a 1.6 m repeat. Some inherited large shells still use coarse projection. |
| Micro-roughness | In use | Packed green drives coat, case smudges and paving. Baked cavities and wet film adjust the response. |
| Macro and micro variation | In use | Metre-scale outfalls and slab settlement combine with the aggregate and a band-limited fine normal. |
| Multi-scale layering | In use | Broad rotated roughness and the 5 cm receiver grid vary a smaller tiling scan. |
| Detail normal maps | In use | A second aggregate sample fades by 17 m. The garden uses the retained joint normal on UV2. |
| Height and parallax | Hold | No reliable matched height channel for the painted systems. Use actual edges, gaskets and hinges. Window parallax only offsets a proxy behind the pane. |
| Triplanar mapping | In use | Shared world-space curb, garden and masonry projections. Fitted hardware retains authored UVs. |
| Stochastic texture sampling | Hold | A second rotated lookup breaks up the dominant repetition without multiple noise-driven texture sets per pixel. |
| Texture bombing | Hold | Fixed service markings and bay-specific staining preserve functional placement. No random sticker scatter. |
| Anti-tiling | Improve | Cross-scale samples, cast joints and non-repeating receiver masks break up the floor. Large brick expanses still repeat. |
| Trim sheets and texture atlases | In use | Shared original meter, warning, HVAC and locker artwork on four inset UV islands. Receiver channels use four private strips. No universal building trim conversion. |
| Decal atlases | In use | The labels sit on the housings as one batched material, with no projector nodes. |
| Curvature-based weathering | Improve | Crevice exposure and surface orientation inform the patina. No signed curvature bake or general edge chipping. |
| Cavity masks | In use | Per-corner visibility on the original Blender mesh localizes oxide on steel, with a separate low-level marine deposit at the quay. |
| AO baking | In use | Blender BVH rays at two ranges. The colour scan remains separate and retains its original pixels. |
| Physically motivated wetness | In use | Falloff from canopy edges, retention at joints, outfalls, aggregate and drain strips, plus slow film accumulation and drying from DayNight. |
| Anisotropic material response | Hold | Coated assemblies have no verified brushed grain direction. Anisotropic sampling of the scans is distinct from directional specular reflection. |
| High-to-low normal baking | Hold | This pass has no separate high-poly master. Keep the supplied scan normals and model the features that alter the silhouette. |

## Architecture and detailing

| Technique | Decision | Evidence |
|---|---|---|
| Urban accretion | In use | New digital displays, power feeds and warning plates fit existing pipe runs on older walls. |
| Interstitial urbanism | In use | Use the surveyed service gaps and the threshold facing the market without changing parcels. |
| Vernacular architecture | Improve | Retain working brick, timber-fronted businesses and marine fittings. The repeated regional shop merchandise remains too generic. |
| Façade articulation | In use | Existing deep frames gain curtains, blinds, darker returns and lower silhouettes behind the glass. |
| Infrastructural layering | In use | Surface cable feed, boots, bolted door, isolators, hinges, rain leaders and intake markings. |
| Human-scale detail | In use | Readable meter bars, turned ceramic shoulders, rolled rims and tile backboard at eye height. |
| Environmental storytelling | Improve | Tea, repair stock and lockers suggest use. The rear collection layout repeats and the display cases remain non-interactive. |
| Material aging and patina | Improve | Selective sheltered oxidation, marine deposits and damp joints. Broad plaster repairs and wall runoff need site-specific masks. |
| Diegetic signage and lighting | In use | Original register stencils and existing projecting enamel signs. No new branded assets. |
| Visual hierarchy | In use | Reduced point glare lets the food display remain legible while the reader stays cool. |
| Foreground, midground and background | Improve | The foreground counter and lit stall lead into the public street. Existing background massing is still visibly repetitive. |

## Rendering and budget

| Technique | Decision | Evidence |
|---|---|---|
| HLOD | Hold | Imported mesh LODs and existing distance bands remain active. A merged district proxy could cover open doors or outlive streamed rooms. No new HLOD claim. |
| Spatial mesh batching | In use | One assembly at each of four streamed blocks. The garden split removes coplanar faces while keeping the same spatial batch. |
| Material consolidation | In use | Four metal slots now share one scan shader. Each passage stays at or below 13 surfaces including new labels and the ceramic backing. |
| MultiMesh instancing | In use | Two mounted pendants per treated market block share a mesh and a local visibility range. Existing storey stacks are retained. |
| Occlusion culling | Improve | The existing opaque-parcel trial cut draws at the Vesper view while North Quay wall p95 rose. Keep the switch optional pending moving portal and shadow checks. |
| Texture streaming | Hold | Retain ordinary mipmapped imports. This run did not stage the isolated Central Exchange streaming experiment. |
| Residency management | In use | Shared existing scans, one packed field and one small label sheet. Engine video and texture peaks are reported separately. |
| Baked versus dynamic lights | In use | Static receivers modulate the fixture footprint. Keep the existing eight-light street pool and one spot per lane. Only the two selected market pairs add spots, fading out by 19 m, with no shadows. Regional fronts replace one source each. |
| Shader complexity reduction | Improve | One field sample replaces per-lamp direct visibility work. Close windows and wet floors add math, and some GPU p95 values still rose. |
| Distance-based simplification | In use | Fine normals and local specular lobes fade by 17 m, room depth by 38–42 m. The hardware keeps its silhouette within the existing lane range. |
| Draw-call optimization | Improve | Compare total and shadow submissions in the measured runs. The Vesper and quay frames remain submission-heavy even with batched fittings. |
