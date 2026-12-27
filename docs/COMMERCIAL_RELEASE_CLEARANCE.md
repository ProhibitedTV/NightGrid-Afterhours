# Commercial release clearance (#547)

Private development is not commercial clearance. Before distribution, independently enumerate the complete export inputs, including private assets, code dependencies, engine notices and generated content. Record each shipped input in a schema 1 inventory (`files`: array of relative paths) and ledger (`entries`: array). Each entry needs path, sha256, category (original, third-party, generated, engine, dependency), status commercial-approved, source, license, evidence, reviewer, review_date. Generated entries additionally require model, checkpoint, output_rights_evidence and human_review. Do not mark unresolved rights approved. Keep evidence and private records outside Git where appropriate.

Run `python tools/release/check_commercial_clearance.py --root /path/to/export-inputs --inventory /path/to/inventory.json --ledger /path/to/ledger.json` before distribution. Nonzero exit blocks clearance. The source check depends on a complete inventory. The Windows build also generates an independent inventory of shipped bytes. Neither check establishes license interpretation or authenticates reviewer assertions.

## Delivered Windows inventory

The Windows workflow uploads `windows-contents` separately from the player archive. Recreate it on the extracted bundle with the following command, choosing a fresh output path outside the game directory.

```sh
python tools/release/check_commercial_clearance.py --windows --root dist --write-inventory windows-contents.json
```

This hashes every loose file including the executable and pack, then reads and hashes each inner PCK entry under the reserved prefix `packed/`. The reader rejects encrypted, patched or malformed archives. Generated import paths can differ from source paths. Keep the source inventory and dependency evidence alongside this record.

For commercial review use `--windows --root dist --ledger /private/windows-ledger.json`. The checker reads the actual package again and requires a reviewed ledger entry for each file and inner payload. An inventory-only success grants no rights. A missing or incomplete ledger blocks commercial clearance. Distribution review, human listening and the separate source audit remain open under #547.

MusicGen noncommercial weights are research-only; ACE-Step exact checkpoint rights must be verified. Review existing radio, fonts, textures, voice and sound assets, likenesses, trademark use, notices and storefront AI disclosures separately.
