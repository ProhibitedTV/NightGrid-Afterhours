# Pinned voice cache bootstrap

Run with the existing dedicated voice Python environment (Python 3.11, Hugging Face Hub). The creator's current environment remains unchanged. Fresh contributors first install a compatible PyTorch/Qwen TTS/faster-whisper environment and FFmpeg according to [audio production instructions](AUDIO_PRODUCTION_STUDIO.md). This lane provisions model weights, not Python, drivers or system dependencies.

```sh
python tools/voice/bootstrap_voice_cache.py --cache-dir /actual/huggingface/hub
```

Read-only offline inventory. Uses the checked-in immutable model pins for Qwen VoiceDesign, Qwen Base and Whisper. Select individual roles with repeated --role design/base/asr. The cache directory must be the actual existing hub cache used by the voice environment. Do not create an unnecessary second cache.

```sh
python tools/voice/bootstrap_voice_cache.py --cache-dir /actual/huggingface/hub --install-missing --accept-model-terms --local-idle-confirmed
```

Only missing or incomplete essential-file snapshots are fetched; the exact pinned revisions remain unchanged. Explicit review of model terms and idle confirmation required. Conservative per-model storage allowances and 25 GiB reserve are estimates, not quotas. Existing HF blobs can be reused by the hub. This checks required primary files/shards, not cryptographic validation of all bytes, auxiliary tokenizer/processor assets or a native inference test. If an offline load fails despite passing this probe, inspect and repair the exact pinned snapshot explicitly. No dialogue is generated, no voice reference changed and no game file published. Full environment provisioning and Stable Audio/ACE-Step bootstrap remain separate tasks.
