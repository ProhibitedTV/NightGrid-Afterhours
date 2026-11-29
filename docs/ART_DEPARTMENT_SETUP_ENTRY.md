# Art Department contributor setup entry point

Start from an existing checkout. The initial setup entry point is intentionally read-only unless explicitly told to provision a single worker. It discovers commands, NVIDIA GPU memory, existing cache directories and whether each setup adapter is integrated in the current checkout. No inference, download, installation, directory creation or automatic model choice on the default command.

```sh
python tools/asset_refinement/setup_art_department.py
```

Python 3.11+ recommended. Use native Windows Python for the local Windows Ollama lane, and Linux/WSL for the CUDA visual and music lanes. Unavailable GPU telemetry is unknown, not a claim that the machine has no GPU. Command presence is not version or model compatibility. Existing creator paths remain valid; contributors should use their actual paths. The main factory still assumes the creator's NAS; independent worker setup does not require it.

After reviewing model terms, confirming other GPU/model consumers are idle, and integrating the corresponding worker setup branch, dispatch a single worker:

```sh
python tools/asset_refinement/setup_art_department.py --apply --worker llm --accept-model-terms --local-idle-confirmed -- --model-store ACTUAL_EXISTING_OLLAMA_STORE
```

For visual setup run in Linux/WSL, set ANUBIS_VISUAL_HOME to the chosen existing or new cache directory and ANUBIS_VISUAL_PYTHON if needed:

```sh
python tools/asset_refinement/setup_art_department.py --apply --worker visual --accept-model-terms --local-idle-confirmed
```

Voice, SFX and music require the actual installed dedicated interpreter via --python before the -- separator; forward the worker-specific paths and options after it. See the worker guides: ART_DEPARTMENT_BOOTSTRAP.md, VISUAL_STUDIO_BOOTSTRAP.md, VOICE_CACHE_BOOTSTRAP.md, SFX_SETUP_BOOTSTRAP.md and MUSIC_CHECKPOINT_BOOTSTRAP.md. These guides become available as their individual branches land. The dispatcher refuses a missing adapter or an older visual/SFX script lacking its explicit setup mode. No shell invocation from model text. No generic all-workers setup, host package installs, automatic license acceptance or GPU-driven model selection yet.

This is a unified inventory and explicit dispatcher, not a fully autonomous fresh-machine installer. Dedicated upstream environments and compatible GPU drivers are still prerequisites. Model weights and generated assets are subject to separate licenses. The repository currently lacks a general public source license; do not infer redistribution permissions from repository visibility.

## Advisory hardware plan

The inventory also reports available host RAM when measurable and an advisory plan based on currently free memory on exactly one observed NVIDIA GPU. It recommends the smaller sequential Qwen/Gemma pair on the reference 12 GiB class GPU when at least 10 GiB is free; larger Gemma remains a separate capacity trial. Low free memory, missing telemetry or multiple GPUs never trigger automatic model selection or downloads. Thresholds are conservative pilot policy, not vendor-published requirements or measurements of model fit. CPU/offload trials need separate qualification. Music suggestions respect the existing profile RAM floors and 8 GiB free VRAM guard. Visual suggestions still require actual CUDA, dependencies and offline cache checks. No action is authorized by the plan.

Use the actual venv Python entry point, including its symlink path; resolving it to the system interpreter would bypass the dedicated environment.
