## Offline SDXL prompt coverage audit

The coastal run reported CLIP truncation. Audit the exact existing prompt strings against both cached SDXL tokenizers, using the image venv (CPU only):

```bash
$ANUBIS_VISUAL_HOME/image/bin/python tools/visual_studio/prompt_audit.py > /path/to/new-prompt-audit.json
```

Use the original catalog by default; for coastal set `ANUBIS_VISUAL_CATALOG` to the absolute committed coastal catalog path and `ANUBIS_VISUAL_OUT` to the existing matching batch path, as required by catalog validation. This reads catalog and cached tokenizer files only. No GPU, diffusion pipeline, weights, generation, or ledger changes. Existing revision marker required; missing tokenizer cache fails rather than downloads. Do not run from or update an active Factory checkout. Output records full prompt, counts, limits and decoded omitted tokens for both encoders. Token coverage is not visual acceptance. Rewrite future prompts only in a new versioned batch after reviewing results; never regenerate the ongoing batch for a warning alone.

The selected `--factory-home` controls both the revision marker and the explicit `hf/hub` tokenizer cache. No inherited `HF_HOME` setting is necessary.
