# ACE-Step music checkpoint bootstrap (Linux / WSL)

Use an existing upstream ACE-Step 1.5 installation and its dedicated Python environment; follow https://github.com/ace-step/ACE-Step-1.5/blob/main/docs/en/INSTALL.md for environment installation. Do not clone a second installation merely for NightGrid. Set ANUBIS_MUSIC_HOME to the actual checkout; the existing Anubis default is unchanged. The WSL factory wrapper also accepts ANUBIS_MUSIC_USER for the existing Linux account. This does not make the full NAS-based production launcher portable yet.

Read-only checkpoint plan, using the ACE-Step environment's Python:

```sh
python tools/audio/bootstrap_music_checkpoints.py --home /actual/ACE-Step-1.5 --profile studio
```

Profiles are the existing legacy, studio, and studio-4b-cpu choices. Only required primary checkpoint folders are selected. The shared VAE, embedding model, turbo model and 1.7B LM are sourced from the official main model repository; optional SFT and other LMs use their own repositories. No checkpoint download or model load for a plan.

After reviewing all model and auxiliary terms, confirm the entire GPU/audio factory and other consumers are idle; run with the same Linux account as the generation worker:

```sh
python tools/audio/bootstrap_music_checkpoints.py --home /actual/ACE-Step-1.5 --profile studio --install-missing --accept-model-terms --local-idle-confirmed
```

The setup reuses existing folders with primary weights, refuses incomplete existing folders rather than overwriting them, resolves exact Hugging Face revisions for missing components and records the revisions before transfer. Downloads are staged on the checkpoint volume; the same pinned staged files can be resumed, and only a missing destination receives completed files. The shared main repository is filtered to the needed component subtrees. Storage planning allowances plus a 25 GiB reserve are conservative estimates, not hard quotas. Existing model folders are never automatically replaced. The per-user music lock is shared with the existing generation runner; operator idle attestation is still required for other applications and cross-user jobs. This primary-weight/shard check is not proof that every auxiliary asset is present, nor a model-load, GPU fit, licensing or listening acceptance. Production fingerprinting and native checks remain required.

Upstream environment, GPU driver, compatible installed ACE-Step API and FFmpeg remain prerequisites. No inference, candidate generation, game asset publication or changes to existing Anubis caches during a read-only plan.
