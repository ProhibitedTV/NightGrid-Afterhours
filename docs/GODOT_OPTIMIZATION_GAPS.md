# Godot 4.7.2 optimization opportunity register — 2026-11-28

Research snapshot: main 313a65dd8ea862f461ef30cb2a4575e73767c3d0. Follow #536 and existing render/streaming work orders; this is a prioritized extension, not duplicate issues or measured gains. Keep 1080p Forward+ Vulkan, 60 Hz authoritative physics, RTX3060 12GB, full visual quality. Existing #650/#651 are separate pending CPU changes.

## Directly observed gaps and small landable pilots

| Rank | Evidence in inspected code | Proposed work and acceptance |
|---|---|---|
| P0 | flora.gd _flush invokes set_instance_transform per instance; RenderBatchOwner.pack_transforms already encodes the same 12-float layout | Reuse existing pack_transforms and MultiMesh.buffer (one upload per batch); exact transform, count, material, AABB, collision and RNG parity; no new global helper. Measure initial build CPU. Separate from spatial batching. |
| P0 | flora.gd already has opt-in --flora-spatial-batches (116m); city_details uses spatial batches | Native whole-city vs spatial A/B, vary cell sizes only after first evidence; draw count, vertex throughput, GPU and CPU p99, same transforms/collisions. Do not reimplement the pilot. |
| P0 | Pedestrian rig already has 12 Hz offscreen / 24 Hz distant / full nearby manual animation | Preserve policy. Audit per-frame repeated clip/camera/parameter lookups and stable speed writes; test accumulated animation delta, music/attention, near transitions, taxi and office paths. No arbitrary freeze or lower animation rate. |
| P1 | Kestrel crimson_micro_normal.png.import uses lossless compress/mode=0, vram_texture=false despite mipmaps and normal_map=1 | Small imported normal-map RGTC/BC5 comparison at same resolution; actual GPU format, memory, close-up/grazing-light parity. Audit other 3D maps by semantic role rather than mass toggle; UI, masks, precision and HDR exceptions. |
| P1 | Sampled glTF import settings for Kestrel fascia and Brickwater laundry neon already enable create_shadow_meshes and generate_lods | Not an unimplemented importer flag. Inventory coverage of procedural ArrayMeshes, opaque static geometry and actual imported shadow meshes; position-identical fused vertex-only shadow meshes including LODs, no decimated substitute in depth prepass. Native shadow and depth correctness. |
| P1 | project.godot pins GodotPhysics3D; known vehicle behavior depends on it | Standalone opt-in Jolt benchmark; same controller and map, fixed 60Hz, test steering/braking/slopes/curbs, contact behavior, player interaction and destruction; native physics time and parity. No default backend switch. |
| P1 | MaterialLibrary creates cached material variants and raw ImageTextures; actual material identity determines Forward+ instancing | Read-only census by mesh/material RID, surface mode and texture format; split opaque parts from true glazing only where verified. Test instance uniforms for cosmetic variants only when equivalent shading, no duplication or lost transparency. Avoid render-server readbacks in gameplay. |
| P1 | Current headless Windows export cannot bake GPU shaders; existing pipeline counters and render studio work already track this | Reuse existing shader baking work order; GPU-capable Vulkan export comparison, cold startup and first-use counters. Distinguish intermediate shader baking from driver pipeline creation. Instantiate hidden safe representative dynamic effects only when counters justify it; no scripts/collision active. |

## Larger pilots, not permission to change defaults

- HLOD, palm/tree impostors, occlusion: existing Art Department assets and work orders; integrate one native-accepted district, compare culling and shading at same visible silhouette. Occluders are CPU cost; exclude glass and portals, preserve collision. Far materials may be simpler only at documented visual equivalence distances. Do not claim absence of all LOD support.
- Resource residency: distinguish preload, parse, import, upload, pipeline compile, activation and release spans. Existing baked maps already removed a ~155ms generation stall. For a demonstrably blocking imported dependency, bounded ResourceLoader threaded requests, poll status, get only once loaded; owner cancellation/generation and main-thread activation. Use WorkerThreadPool only for isolated expensive data tasks; no shared Resource mutation or GPU readbacks. Test cold/warm drive, entry/exit, teleport, repeated unload and save.
- Interior rendering: survey room geometry, visibility and light costs before adding portal or occluder policy. Reuse the accepted isolated Synaxis bake for candidate lighting work; preserve dynamic witnesses, transitions, weather and day/night. No global bake replacing dynamic lighting.
- Physics/AI: inventory collision shape counts, static vs dynamic, active and sleeping bodies, collision layer masks and broadphase. Keep existing road graph and sidewalk certification; do not add navmesh/RVO agents just because Godot offers them. If future navigation uses agents, stagger replanning and simplify nav polygons.
- Native driver comparison: Vulkan baseline vs opt-in D3D12, same hardware/settings; no assumption faster. Investigate stalls with small viewport CPU/GPU intervals separately (present/OS scheduling/catch-up); existing F8 and post-draw traces are authoritative.
- Dynamic texture mip streaming appears in unstable/latest Godot docs, not verified available in pinned 4.7.2. Do not use it as a current implementation dependency. Current VRAM approach: imported BCn formats, mipmaps, sharing, bounded resource residency. Engine upgrade research separate.

## Acceptance
One change at a time, exact source, identical 1080p settings/route/weather/driver; cold and warm, p50/p95/p99/max, >16.67/33.3/50ms counts, script/physics/render CPU/GPU, pipeline deltas, actual RAM/VRAM, draw/primitive counts, resource counts, screenshots and gameplay parity. No forecast FPS improvement. Prefer bulk flora upload and import/material census next; native A/B for existing spatial batches and opaque occlusion can proceed independently when Anubis is available.

## Primary documentation (Godot 4.7)
- https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html
- https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html
- https://docs.godotengine.org/en/4.7/classes/class_arraymesh.html
- https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/importing_images.html
- https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html
- https://docs.godotengine.org/en/4.7/tutorials/physics/using_jolt_physics.html
- https://docs.godotengine.org/en/4.7/classes/class_resourceloader.html
- https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html
- https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/shading_language.html
- https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_optimizing_performance.html
