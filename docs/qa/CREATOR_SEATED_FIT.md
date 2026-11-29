# Private seated character fit review

The actual Lantern Cup banquette top is 0.78 m, whereas the existing executive chair is about 0.555 m. Do not reuse the executive hip offset across both environments. Five café patrons have distinct identities and prop behaviors. The proposed donors are temporary fitting candidates only; none replaces the production actor.

After this QA branch is integrated, stage the approved local bank and import in Godot 4.7.2. The tool requires #584 (already merged), not the standing venue changes in #700. On Anubis run from the existing checkout:

```powershell
$revision = git rev-parse HEAD
& $godot --path . --script res://tools/review_creator_seating.gd -- "--revision=$revision" "--out=C:/NightGrid-QA/seated-fit-$($revision.Substring(0,8))"
```

Use a fresh external output directory. Do not upload private screenshots or the bank publicly. Optional headless run measures candidate ankle/knee locations but cannot capture screenshots. Rendered review uses actual Lantern Cup geometry plus a neutral ambient light; it is not production-lighting or performance evidence. The report records the supplied revision, actual bank manifest hash, every proposed donor, hip anchor and ankle/knee positions. Ankle height is triage only; inspect knees/feet against bench, shoe soles, hand props, clothing, facing, backrest and gaze in every image before replacing any patron. The current taxi static pose is explicitly provisional. Unsupported rigs remain rejected; no game or bank edits are made. Named office leads and courier locomotion are unaffected.

Next: measure workfloor seat types independently, preserve hand-prop sockets and authored clips, then replace actor families only with accepted fit evidence.

CI runs `godot --headless --path . --script res://tools/review_creator_seating.gd -- --check-tool` to parse and validate the five donor mappings without staging private assets. This does not exercise actual imported skeletons. A partial local review retains its JSON evidence but exits nonzero if fewer than five candidates could be measured.
