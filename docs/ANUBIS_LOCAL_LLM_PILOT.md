# Anubis local LLM design pilot

Prior creator architecture: existing **Windows Ollama stays untouched** because Novel Generator uses it. Qwen 3.5 9B was the initial local scripting/art-production model; Qwen 3.5 and Gemma were proposed art direction models. The prior inventory was four models totaling 37.3 GB; exact tags must be discovered, never guessed or downloaded. Use local/open-weight only, no cloud fallback, no game runtime inference.

From the existing game or Factory checkout in Windows CMD after this PR is available:

```bat
wsl -d Ubuntu -u root -- bash tools/asset_refinement/run_local_llm_pilot.sh --list
```

This is read-only. It connects to the Windows loopback API via existing Windows curl from WSL. No LAN listener, server restart, model migration, pull or change to Novel Generator. Inspect exact tags, digest, parameter size and quantization. Compare Qwen 3.5 and Gemma first if locally available; use explicit tags copied from inventory. Do not start a pilot while Novel Generator or other GPU work is active. Local model licensing and server-local inference must be confirmed separately (cloud-name filters are not a network sandbox).

```bat
wsl -d Ubuntu -u root -- bash tools/asset_refinement/run_local_llm_pilot.sh --execute --local-idle-confirmed --model EXACT_TAG_ONE --model EXACT_TAG_TWO --batch llm-pilot-001
```

Replace placeholders; one to four selected local models, sequential, same brief and seed. Requires current idle Ollama; no automatic eviction of another consumer's loaded model. Existing Factory locks and resource guard protect the WSL client; an external Windows Ollama server may continue inference if a request is interrupted, so check running models before other GPU work. This is not a hard VRAM ceiling or proof of offline behavior; inspect the local GPU telemetry. No external process is killed. No model or game files are modified. No game engine dependency.

Output: NAS Visual/Gen2/llm-pilots/<batch>, immutable contract, per-model candidate and completion record. Existing output refused, partial outputs are not promoted. Four structured role proposals per model, same inputs for comparison. No LLM output executed or passed to shell or Godot. Human review checks specificity, coherence, originality, material realism, dimensions, LOD/collision and scope. Later author independent role contracts (world design, art direction, narrative, QA), compare outputs and route by demonstrated strengths. Never auto-promote into production. Model fit, latency, rights, artistic results and native tests remain outstanding.

API references: https://docs.ollama.com/api/tags ; https://docs.ollama.com/api/ps ; https://docs.ollama.com/api/generate .

## Review after the first run

```bat
wsl -d Ubuntu -u root -- python3 tools/asset_refinement/local_llm_review.py --batch llm-pilot-001 --format markdown
```

The review command is read-only: it verifies the complete record and exact candidate count, contract and content digests, schema and model identity; rejects extra or incomplete files; and prints each role's proposals side by side with a human scoring rubric. It never invokes Ollama, executes model text, writes to the NAS or selects a winner. These hashes detect accidental inconsistency, not a malicious actor who can rewrite every record. No score or production approval is inferred.

## Native completion troubleshooting

Initial Anubis run reached Ollama but stopped at the first completion gate; the old error did not retain the reason. For known Qwen 3/3.5 and Gemma 4 families, the pilot now explicitly sends `think: false` (top-level Ollama generate field). Other families retain their default. The batch contract records this policy; the review reader still accepts original complete batches. Each inference prints the model, requested thinking mode, completion reason, token count, response/thinking lengths and elapsed time. No raw reasoning is recorded. A non-stop, wrong-model or invalid-schema result remains rejected. Use a fresh batch ID; preserve the original incomplete batch. Keep Novel Generator idle. Native success still requires a rerun. See https://docs.ollama.com/capabilities/thinking .

## Content-quality correction (contract v2)

Native batch llm-pilot-002 completed both models but their proposals were headings rather than useful design content. Version 2 requests role-specific concrete deliverables and requires at least 180 characters and 25 words per proposal; headings-only responses are rejected. The existing 600 character ceiling and digest checks remain. Length is only a screening heuristic, not proof of useful or accurate design. Review supports the original version 1 batches for historical inspection, explicitly labels them structural-only, and never promotes either version automatically. Use a new batch ID. Native v2 test remains required.
