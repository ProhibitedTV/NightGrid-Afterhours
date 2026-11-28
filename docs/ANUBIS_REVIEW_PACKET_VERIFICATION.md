## Existing review packet integrity

After reboot or interrupted recovery, verify an existing packet without repackaging or regeneration:

```bash
python3 tools/asset_refinement/verify_review_packet.py /mnt/z/NightGrid-Afterhours/Visual/ProductionRuns/<batch>/<packet>.zip
```

Requires only the Python standard library and tracked review_packet.py. Read-only; bounded archive size and expanded payload, member allowlist, unique filenames and JSON index keys, CRC checks during reads, manifest hashes and coverage counts. Use the actual packet path. Verify its separately recorded SHA-256 if available to establish identity. A self-consistent archive can be forged; this is not native acceptance, rights clearance or source authenticity. Never overwrite or edit the original production ledger. Run from a separate checkout or pinned revision after current recovery, not by changing a running Factory checkout.

The verifier also cross-checks internal refinement/preview indexes, their manifest hashes, the LOD0 reference, and the contact-sheet source hash and pages. For #603 use `--candidate <exact-key.v1-or-v2>` (repeat for each exact reviewed key) to return all matching refinement/preview IDs and manifest/LOD0 hashes. It does not choose a variant or prove that the referenced private GLB is still present. Compare the returned hashes to the actual NAS files before fitting; independently record the reviewed packet SHA and rights/visual approval. Unmatched keys fail instead of selecting alternatives.
