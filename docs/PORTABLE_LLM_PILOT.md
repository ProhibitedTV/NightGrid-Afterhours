# Standalone portable LLM candidate pilot

The existing Anubis launcher is still the correct path on the creator's workstation: it coordinates WSL factory locks, shared resource telemetry, and the mapped NAS. Do not bypass it with this standalone lane.

For a separate contributor machine running Ollama locally on native Windows or Linux, use the installed Python 3.11+ interpreter:

```sh
python tools/asset_refinement/portable_llm_pilot.py --list
```

Create or choose an existing local directory outside the game checkout. Review model terms, confirm the selected cached models are local-only and other GPU/model consumers are idle. Then run with explicit model tags and a new batch name:

```sh
python tools/asset_refinement/portable_llm_pilot.py --execute --local-idle-confirmed --output-root ACTUAL_EXISTING_LOCAL_DIRECTORY --model qwen3.5:9b --model gemma4:12b --batch llm-pilot-001
```

Same brief, strict JSON schema, model identity checks and digest-bound candidate output as the Anubis pilot. Files are written only beneath the chosen output's Gen2/llm-pilots directory. Existing batches are refused. No default output, no downloads, no automatic promotion. Use the separate contributor model bootstrap for missing models.

The local directory must exist, be outside the repository, and have at least 25 GiB free. The guard checks directory identity and redirected output paths before records. This is for a stable local volume, not a mount recovery or arbitrary network storage solution. The local per-user lease prevents overlapping portable runs under the same account. If interrupted by a hard crash, inspect the actual process and Ollama state before manually clearing the stale ~/.nightgrid-portable-llm.lock. No cross-user or cross-app GPU scheduler; no hard VRAM/thermal protection in this standalone adapter. Use the guarded Anubis launcher on Anubis, do not overlap it with this adapter. The loopback request rejects redirects and proxies, but operator confirmation of server-local inference is required; it is not a network sandbox. Socket timeout is not an end-to-end wall-clock deadline. Native contributor inference remains unverified. Outputs remain human-review candidates only.
