## Sealed raw-batch recovery audit

After the active worker exits, run from a separate validated checkout:

```bash
python3 tools/asset_refinement/sealed_batch_audit.py /mnt/z/NightGrid-Afterhours/Visual/visual-coastal-detail-001 --require-complete
```

Reads the existing catalog.lock.json and reconstructs exact historical job IDs and seeds without importing current catalog settings. Checks each image/mesh metadata job and actual bytes, including mesh input image hash. Optional `--expected-lock-sha256` compares an independently recorded lock-file hash. Reports missing/incomplete/invalid files, blocked meshes and unexpected candidate-bank entries. No writes, mounting, downloads, GPU, regeneration or ledger edits. A live scan is informational only and may race the worker; use a quiescent batch for final evidence. This verifies raw byte integrity, not GLB structure, refinement, rights, aesthetic or runtime acceptance. A self-consistent lock can be fabricated; compare independent source evidence. Synthetic fixtures are not actual art.
