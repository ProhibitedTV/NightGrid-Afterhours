# Visual studio first-time setup (Linux / WSL CUDA)

The standalone visual studio can now provision the existing SDXL and TripoSR workers separately from asset generation. No NAS or creator-specific Windows account is required for this lane. Python 3.11, Git, Bash, flock, NVIDIA driver/CUDA visibility and adequate disk space are prerequisites. Review model and auxiliary licenses first; public repository access does not grant rights to model weights or generated assets.

From an existing checkout in Linux or WSL, after confirming no other GPU consumer is active:

```sh
export ANUBIS_VISUAL_HOME="$HOME/.local/share/nightgrid-visual-v1"
bash tools/visual_studio/run_anubis_visual.sh setup --accept-model-terms
```

Anubis operators should preserve their actual existing ANUBIS_VISUAL_HOME (typically /root/.local/share/nightgrid-visual-py311); do not use the example path to create duplicate caches. Existing setup and readiness markers trigger an offline cache probe, not downloads. A partial cache with a missing readiness marker loads only the missing backend. Existing environments marked complete are reused; if an already-marked cache is corrupt, setup fails closed rather than deleting or replacing it. The legacy initial dependency installer remains shared, using separate environments and its pinned TripoSR source; partially installed dependency environments may need manual repair. The setup mode requires 55 GiB available for missing workers (planning allowance plus reserve), checks a 25 GiB reserve before/after backend loads, and cannot enforce a hard filesystem quota. Model tag resolution on first access is recorded in existing revision files; auxiliary DINO and rembg provenance remain subject to the original worker contract. These are not fully reproducible lockfiles or a commercial clearance.

No candidate generator runs during setup. Backend initialization may download model weights and temporarily use GPU/RAM; workers are sequential and release resources on process exit. Offline cache probes verify selected configuration/weight files, not every possible inference path. If the existing readiness markers are present but verification fails, investigate rather than rerun a blind install. The full end-to-end production factory still has creator-specific paths and is not yet portable. Voice, music and additional research-model setup are separate work.

After setup succeeds, run a deliberate smoke candidate in a chosen output location, keeping production offline:

```sh
export ANUBIS_VISUAL_OUT="$HOME/nightgrid-candidates/visual-001"
export ANUBIS_REQUIRE_EXISTING_SETUP=1 HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1 PIP_NO_INDEX=1
bash tools/visual_studio/run_anubis_visual.sh smoke
```

No game files are automatically modified. No claims of native setup success until this runs on a real contributor machine. The existing standalone generation invocation retains its legacy behavior for backward compatibility; use the explicit setup path and offline flags for new installations.
