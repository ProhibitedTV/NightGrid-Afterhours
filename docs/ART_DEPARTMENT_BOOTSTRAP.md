# Art Department contributor bootstrap

The production operator was originally written for the creator's Anubis workstation. A public checkout should not assume its drive letters, account name, hardware, installed models or credentials. Separate explicit online provisioning from routine offline candidate production. Do not silently download, upgrade, replace or delete models during rendering.

## First supported bootstrap lane: local design LLMs

Install Python 3.11+ and Ollama using their official distribution and start Ollama on loopback. Run from the existing repository on the operating system hosting Ollama (Windows CMD or native Linux shell):

```
python tools/asset_refinement/bootstrap_local_llm.py
```

Read-only inventory and missing-model plan. Default pair: qwen3.5:9b and gemma4:12b. Optional explicit --model tags: qwen2.5:7b, gemma4:26b-a4b. The largest model is not the default and may require CPU offload. Review model terms upstream before installation; repository access is not a model license.

To allow the bootstrap to fetch **only missing** selected tags, after confirming no other Ollama consumers are active and the actual server store directory already exists:

```
python tools/asset_refinement/bootstrap_local_llm.py --install-missing --accept-model-terms --local-idle-confirmed --model-store ACTUAL_MODEL_STORE_DIRECTORY
```

Use the actual server model store (Windows often %USERPROFILE%\.ollama\models; Linux service commonly /usr/share/ollama/.ollama/models; custom OLLAMA_MODELS overrides). Quote paths with spaces. The tool cannot discover the daemon's real storage path, guarantee download size, or prevent unrelated applications from accessing the daemon. The supplied store path is an operator attestation; the planner uses conservative size allowances and a 25 GiB reserve, not a filesystem quota. Pulls are sequential, existing selected tags are not re-pulled, digests are checked afterwards, and the tool never changes server config. No runtime inference or downloads on a plain inventory. Tags are mutable on upstream: preserve observed digest before qualification; missing-model setup is not reproducible pinning by itself. Model license/rights and local inference acceptance remain distinct.

## Visual/audio and complete factory setup: remaining portability work

- Existing visual studio launcher tools/visual_studio/run_anubis_visual.sh contains initial separate Python/CUDA dependency setup and a pinned TripoSR code checkout. Existing check_worker_cache.py is a read-only offline readiness probe. Extract explicit setup-only steps, pinned model/auxiliary cache downloads, environment checks and offline load validation before offering general one-command bootstrap.
- Parameterize NAS/output root, Windows/Linux Godot executable paths, music environment and character directories rather than assuming Anubis. Do not remove fail-closed mount protection or disk reserves.
- Expose explicit setup profiles for image/mesh, Blender, Godot, voice, SFX, music and optional research models; reuse matching environments, pin immutable weights, review gated licenses, support missing-only/resume, log setup and separate verification. System package installers and GPU drivers remain explicit prerequisites until tested.
- Keep creator's existing Windows Ollama/Novel Generator untouched. No default production downloads, no implicit cloud inference, no automatic promotion.

This first PR is a working model-bootstrap lane, not a tested turnkey install of the entire factory. Repository README currently states there is no general public source license; a maintainer must choose and add one if open-source reuse is intended, preserving third-party asset/model/music rights.

Upstream: https://docs.ollama.com/api/pull ; https://docs.ollama.com/faq ; https://ollama.com/download .
