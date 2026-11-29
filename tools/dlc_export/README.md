# Isolated exported DLC fixture (#644)

This is a test-only export experiment, independent of #645's synthetic PCKPacker and offline manifest validator. No production export presets, game saves or Steam code are changed.

The Python driver generates a miniature source project, two explicit selected-scene export presets, a base boot scene, and an optional scene with an imported SVG texture dependency. It runs Godot 4.7.2's real Linux release exporter for the base executable/PCK and --export-pack for the optional PCK. It removes the temporary source project before launching the delivered executable. Four independent processes check absent, installed, tampered and removed content. It checks no optional scene/texture exists before mount, hash eligibility, load_resource_pack(..., false), scene instantiation and imported texture dimensions. No actual game assets are shipped.

Run on Linux with Godot 4.7.2 and matching export templates: python3 tools/dlc_export/probe.py --godot godot.

This does not prove the complete PCK entry inventory is collision-free: export-pack can include shared engine-generated metadata and other implicit resources. Nor is it a production entitlement check, save migration, Windows native renderer test, benchmark or commercial clearance. The next gate is inspection of exact PCK inventories (including remaps/UID metadata), an explicit safe policy for generated metadata, and equivalent Windows exported fixture. Keep any actual optional resource out of all_resources until separate production export presets are validated.

Official references: https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html and https://docs.godotengine.org/en/stable/tutorials/export/exporting_pcks.html . CI acceptance is required; no pass is claimed before results.
