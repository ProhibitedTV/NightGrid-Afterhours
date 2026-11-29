# Stable Audio SFX setup-only lane

Use the upstream Stable Audio 3 environment described in [SFX authoring](SFX_AUTHORING.md). This setup-only command initializes the already-installed upstream worker and acquires required model files if absent, without generating or staging any effect. It uses the existing SFX model pin when present. New installs resolve and preserve the primary checkpoint revision. Auxiliary encoder resolution remains upstream-managed. Review gated weights and commercial eligibility first; authenticate yourself if required. No credentials are collected or committed.

From the game checkout with the upstream environment's Python, after ensuring all other GPU/audio work is idle:

```sh
python tools/audio/sfx_batch.py --setup-only --device cpu --upstream-root /actual/stable-audio-3 --upstream-sha EXACT_40_HEX_COMMIT --rights-checked --local-idle-confirmed
```

Use the real upstream checkout SHA (git -C /actual/stable-audio-3 rev-parse HEAD). This compares checkout identity but does not prove that the installed package is from that checkout. CPU is the conservative default for this initial check. Set the actual existing HF_HUB_CACHE before launching; avoid duplicate downloads. The loader reuses existing hub blobs and may perform network requests during approved setup. The 40 GiB free-space requirement is a conservative planning allowance, not a measured model size or hard quota. A setup run can fail because of access, dependencies, hardware or storage. No automatic replacement of existing published SFX. No generation, no candidate or published audio writes. A local untracked model pin under dist may be written. No full-system installer or offline inference guarantee yet.

Do not run this against Anubis merely to re-download existing weights. Existing production remains unchanged. The dedicated Python environment, upstream installation and license access remain prerequisites.
