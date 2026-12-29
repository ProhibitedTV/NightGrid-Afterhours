# Asset Forge catalog, version 1

Run `python tools/asset_forge/catalog.py` and `python -m unittest discover -s tools/asset_forge -v` at the repository root. Both operate offline. No installation, downloads, automatic rehashing or runtime hooks are needed. [The catalog](../../tools/asset_forge/catalog.json) is the worked fixture. Its first model is the existing Brickwater service spine at (-87, 0, 87) on parcel (-2, 1).

See [material preparation](MATERIALS.md) for the two shared Brickwater surfaces and their native comparisons.

## Registration

Each entry has one dotted family ID, a positive integer build, a type (architecture, prop, character or vehicle) and an acyclic list of dependency IDs. List one canonical GLB or glTF and its matching res:// target. Register every input, material, local license record, output, integration owner and external buffer once in files, with its repository path, byte count and SHA-256. Use exact bytes for binary payloads. Python, GDScript, shaders, scene text, JSON and Markdown normalize CRLF to LF before measurement. Use catalog.fingerprint to inspect a file. Review changes against the original provenance record before editing any hash.

The checker confines reads to tools, docs, assets/models, assets/pbr, scripts and scenes. Source origins are recorded for review. It never follows URLs. Each file belongs to exactly one source. Original project work requires a repository record and retains the project's distribution restrictions. Poly Haven CC0 material sets require their recorded URLs, declared license and every local texture hash. The shared Poly Haven record itself is counted once. An unknown authority needs a reviewed adapter before use.

Geometry uses metres, Y up, an explicit forward axis and local pivot. Specify collision ownership (none, host or separate), authored or imported LODs, near and far triangle targets, surfaces, materials and maximum texture edge in pixels. The [geometry and review checks](VALIDATION.md) measure the imported service mesh against the far limit. The existing host owns collision for the service spine. No collision is added to its lamps or trim.

## Review stages

A candidate is a registered local model under review. Generated requires a matching output in the build receipt. Integrated also requires its GDScript or scene binding. Native approval is locked. No creator decisions have been registered in v1. A future reviewed registry change must bind that decision to both the selected reference and native frame hashes, following the [concept workflow](CONCEPT_TO_GAME.md). A build alone never promotes anything.

## Existing owners

| Existing record | Role |
| --- | --- |
| [Urban inventory](../../tools/urban_asset_catalog.json) | Keep the existing IDs and original locations for reusable surfaces and prop kits. |
| [PBR sources](../../assets/pbr/polyhaven/SOURCE.json) | Retain upstream bytes, URL, license and digests for each shared map. |
| [Pedestrian inputs](../../tools/pedestrian_asset_sources.json) and [conversion notes](../../assets/models/nightgrid/pedestrians/SOURCE.md) | Preserve the publisher and converted hashes separately. This first catalog does not reimport people. |
| [Courier](../../tools/prepare_courier_glb.py) and [Crane & Gear](../../tools/author_crane_gear_gltf.py) | Keep existing authoring, skeleton and licensing checks. Add adapters to their receipts before registering them. |
| [Brickwater receipt](../../assets/models/nightgrid/brickwater_alley/SERVICE_SPINE.json) | Original geometry and masks, shared licensed material maps, existing shader owner and scene references. |

An empty assets array is valid. No private source file or concept image belongs in a game package.
