# Runtime engineering standard — Godot 4.7 / Forward+ Vulkan

Parent work: #536 and #32. Target: realistic authored Morrow Bay, RTX 3060 12 GB, 1920×1080 at 60 FPS (16.67 ms frame interval). CPU and GPU execution overlap; neither should be assigned arbitrary additive budgets. This is a policy and candidate inventory, not measured gains.

## Current baseline inventory

At main `9ec897e733b3160ad04361d8b003468167a27dc8`: 214 runtime GDScript files, 1,900,330 source bytes. The largest are world.gd (280,007 bytes), city_details.gd (68,336), game_menu.gd (67,631), synaxis_office.gd (54,564). Size indicates review scope, not runtime cost. Existing RenderBatchOwner provides explicit RenderingServer RID ownership; existing StreamProfile and F8 recorder provide timing evidence. The city texture bake already removed a measured first-use stall; do not recreate that pipeline.

## Rules for new and existing systems

- Measure inclusive and self time in Godot's profiler, and native frame intervals with the existing recorder. Separate script, physics, render CPU, render GPU, shader pipeline and OS/presentation stalls. Record exact commit, GPU driver, settings, route, cold/warm runs and p50/p95/p99; compare identical workloads. No FPS claim from source counts or headless CI.
- Keep authoritative gameplay on its existing fixed-step owner; presentation may interpolate. Prefer typed fields, typed APIs, cached stable references, shared read-only resources and exact dirty-state checks. Avoid allocation, full-tree search, repeated sorting, disk access and repeated engine setter calls in hot loops. Use a bounded spatial index where exact neighborhood semantics can be retained.
- Decompose world.gd by extracting one cohesive owner at a time, starting with pure data transformations and explicit input/output contracts. Keep existing signals, persistence, ordering, pause/restore behavior and regression tests. Do not split by arbitrary line count or rewrite in another language merely for style. Consider C++ GDExtension only for a measured pure computation that remains limiting after algorithmic improvements.
- Use spatially bounded MultiMesh groups for repeated scenery: balance culling against increased draw submissions. Current flora.gd groups the entire city by mesh/material; a partitioned A/B pilot should preserve every transform, material, collider and RNG call and compare native GPU timing and draw counts. Imported authored botanical assets must use the same principles. Use HLOD/occlusion only after near/far visual and portal checks; never remove gameplay collision as a rendering optimization.
- Prefer reusable mesh/material/texture families, offline UV/PBR baking, authored LODs and immutable imported assets. Track actual VRAM and RAM residency rather than equating disk size with GPU memory. Evaluate texture format and mip costs with real screenshots and native metrics. No unapproved material, shadow, geometry or population reductions.
- Schedule independent CPU-only data jobs using a bounded worker pool only after profiling. Do not access the active scene tree or concurrently mutate shared resources from worker threads. Poll threaded resource loader status before retrieving a result; commit scene changes on the main thread with generation/cancellation ownership. Join outstanding workers before freeing owners. Avoid GPU readback and synchronization on workers.
- Track pipeline compilation counters separately from resource loading. Prepare representative material/mesh variants ahead of predictable traversal, stage construction under a budget, and evaluate shader baking on a GPU-capable export host rather than assuming headless export can bake it. Preserve the existing collision fallback and save/teleport behavior.
- Every cache, pool, timer, signal, worker and server RID needs a named lifetime owner and a teardown test. No speculative deletion based on string-reference absence. Check dynamic paths, resource UIDs, manifests, save keys, imports, export rules and private intake before retiring a path. Prefer eliminating duplicate ownership over adding more abstraction.

## Audit workflow

Run `python tools/audit_overhead.py > overhead-inventory.json` and `python tests/test_audit_overhead.py`. The existing audit reports file sizes, literal references, duplicate candidates and lifecycle markers. The frame-helper extension follows same-file bare function calls from both frame callbacks, records a shortest discovered call chain and avoids recursion loops. It is lexical and intentionally incomplete: member dispatch, inheritance, signals, multiline strings, execution frequency and runtime cost require manual review and profiling. Prioritize repeated hot-path work, not a count of findings. Never automatically delete or gate changes on raw finding counts.

## Next bounded lanes

1. World orchestration: separate pure snapshots/queries from mutations; preserve full external APIs and tests.
2. Flora and static render batches: native A/B spatial partitioning, draw/GPU/CPU/VRAM evidence.
3. Audio and animation: owner lifetimes, unchanged engine writes, prewarm and offline asset generation.
4. Streaming and shader preparation: stage timing, first-view pipeline events, explicit cancellation.
5. Resource and code consolidation: exact duplication candidates, semantic reference proof, lifecycle parity, package size. Merge small independently reviewed slices after exact-head CI; native fidelity/performance acceptance remains separate.

## Primary Godot references

- [General optimization](https://docs.godotengine.org/en/4.7/tutorials/performance/general_optimization.html)
- [CPU optimization](https://docs.godotengine.org/en/4.7/tutorials/performance/cpu_optimization.html)
- [GPU optimization](https://docs.godotengine.org/en/4.7/tutorials/performance/gpu_optimization.html)
- [MultiMeshes](https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html)
- [Thread-safe APIs](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html)
- [ResourceLoader](https://docs.godotengine.org/en/4.7/classes/class_resourceloader.html)
- [Pipeline compilation](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html)
