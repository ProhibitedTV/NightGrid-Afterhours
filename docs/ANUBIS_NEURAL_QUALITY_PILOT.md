# Anubis multi-model quality qualification — Night 3

Night 2 completed with 236 concepts, 196 raw meshes, 195 refined candidates and 40 materials. Technical import is not visual approval. Creator reaffirmed the planned local multi-AI architecture: sequential specialist workers, not replacement by procedural-only geometry. Existing #595 and qualification gate remain authoritative. No production model switch yet.

## Immediate experiment
Run from the existing Factory checkout (no clone), with Z mounted:
```
python3 tools/asset_refinement/neural_pilot_inputs.py --library /mnt/z/NightGrid-Afterhours/Visual --out /mnt/z/NightGrid-Afterhours/Visual/Gen2/neural-paired-001
```
Copies four hash-bound existing concept images and their original raw meshes into a new review-only directory. Cases are organic plant, appliance, thin grate, arcade cabinet. No image regeneration, no GPU, no model setup or approval. Preserve all Night 1/2 outputs. The benchmark compares identical input bytes and records preprocessing separately.

## Model order
1. SAM 2.1 Small vs existing rembg U2Net: compare isolation, holes/thin edges, multi-object ambiguity; reject concept collages instead of picking a mask blindly. Upstream Apache-2.0 checkpoint/code claim; exact revision and dependencies still reviewed. https://github.com/facebookresearch/sam2
2. Stable Fast 3D vs TripoSR on the same four images: separate environment, pinned code/weights and rembg dependency, local checkpoint path, single-image batch, 1024 atlas. Upstream reports ~6GB VRAM, not a measured Anubis result. Community license conditional; explicit legal/setup approval required before downloading gated weights. https://github.com/Stability-AI/stable-fast-3d and https://huggingface.co/stabilityai/stable-fast-3d
3. SPAR3D research challenger if SF3D insufficient, independently qualify license and code. https://github.com/Stability-AI/stable-point-aware-3d
4. Depth Anything V2 Small: optional depth cue, not independent true multi-angle geometry.
5. FLUX.2 Klein 4B and Z-Image-Turbo: isolated concept comparison using the same single-object brief; lower-resolution/offload or appropriate quantization tested explicitly. Klein's upstream published ~13GB VRAM exceeds the RTX3060's nominal 12GB; don't promise full precision. https://huggingface.co/black-forest-labs/FLUX.2-klein-4B
6. UniRig and Kokoro remain dedicated character/audio qualification, not blocked on static prop results.

Run one GPU worker at a time under existing factory and run locks/resource guard; cache models outside the game tree, maintain 25GiB SSD/10GiB NAS reserves, proposed 10GiB peak VRAM pilot threshold. No implicit installs or model swaps; no concurrent production. No actual local model availability assumed. Use exact source revision, hashes, environment freeze, auxiliary licenses and offline inference proof. Record actual peak memory and elapsed time, output bytes, geometry/component counts, proportions, real UV/texture/material evidence, six matched views, LOD and collision budgets, Godot 4.7.2 structural imports and native Forward+ visual review. Same inputs for each candidate; no claim of quality from triangle count. Retain old baseline. Once qualified, add explicit catalog-selected adapter behind #595; commercial review distinct from technical benchmark.

Engineered hard surfaces and botanical assets still benefit from deterministic generation and AI material/concept assistance. Reuse existing Gen2 grate, Synaxis kit and botanical bank; no wholesale rerun. The desired architecture is multiple specialist neural and procedural workers, with routing by asset type, not a single universal model.
