# Independent private creator delivery check

After local packaging, retain the original staged bank.json outside the delivered directory. Run from the existing source checkout:

```powershell
python tools/verify_creator_delivery.py C:/NightGrid-QA/private-build --revision FULL_SOURCE_COMMIT --bank-manifest assets/creator_character_bank/bank.json
```

The verifier checks transfer integrity, all 24 candidate identities and hashes against the independently retained manifest, distribution marker, and recorded strict/packaged verification checks. Legacy four-cast builds continue to use the original command without `--bank-manifest`. The private option must not be omitted for a private build. This does not independently verify the contents of the PCK, execute native code, or approve distribution. For a trusted locally built EXE, separately run its `--headless -- --verify-character-bank EXPECTED_MANIFEST_SHA256` diagnostic and inspect the result, then perform native gameplay review. Never upload private payloads.
