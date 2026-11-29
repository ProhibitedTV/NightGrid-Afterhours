# Ground-floor controlled bake trials (#598)

Native diagnostics from #599 confirmed ReceptionReturn's control was 1.0000 at both samples, shaded lower 0.0000 and center 0.000179, below the unchanged 1/255 lift gate; both other witnesses passed. Known-good reception replay passed. These are operator-reported native results, not CI reproduction.

The existing shell has emissive ceiling practicals at x ±3.7, with the main reception luminaire at (3.7,3.294,7.5); ReceptionReturn is (7.3,1.5,8.55). The baked envelope has no Light3D and environment disabled. A real local illumination shortfall or probe interpolation is plausible, not established cause.

One-factor scratch experiments (not live scene edits):
- `python3 tools/lighting/automation/prepare_pilot.py --profile synaxis-ground --experiment probe16 --out <fresh-directory>`: default subdivision 8 to 16, same emitters, energy and bounces.
- Same command with `--experiment bounce6`: default 3 to 6 bounces, subdivision unchanged, energy 1.0.
- Run existing guarded run_pilot.ps1 for each separate directory sequentially. Record all witness lower/center values, control, atlas dimensions/bytes, elapsed time and native renderer. Compare against Night 1 baseline and known-good reception.
- Only after both results, consider localized authored emissive fixture coverage or targeted probe layout, each in a separate experiment. Do not inject ambient/direct fill or alter witness geometry, positions, thresholds, exposure or camera.
- Experiment settings are recorded in inputs.json; source scene hash and staged hash retained. No live bake/ledger overwrite. Even a passing experimental bake needs deliberate scene integration and native gameplay review; not a replacement for the original run.

Godot 4.7 docs: https://docs.godotengine.org/en/4.7/classes/class_lightmapgi.html . Denser probes improve spatial accuracy at bake/size cost; extra bounces may improve indirect transport. Neither guarantees a fix.


## Native trial outcomes (operator report Nov 28)

| Case | Approach | Staff | Return |
|---|---:|---:|---:|
| Baseline | 0.13596 | 0.06857 | 0.00000 |
| probe16 | 0.13596 | 0.06857 | 0.00000 |
| bounce6 | 0.14923 | 0.00000 | 0.03257 |

All realtime readings zero; threshold remains 0.003922. Both trials structurally valid but rejected. The subdivision trial made lmbake 5.9x larger with no improvement. Extra bounces alone shifted the shortfall. Neither setting is a production change.

Next trial: `--experiment return-fixture` in a fresh scratch project. Add one copy of the existing 3.29m reception luminaire at (6.55,3.294,8.55), same emissive diffuser and five receiver meshes; expected total 16 receivers, seven original probes, default bounce/subdivision. This placement is a provisional local lighting design, not surveyed or approved; it stays inside the shell's east wall, on a different ceiling row. No runtime Light3D, no global energy change, no moving witnesses, no changing acceptance. Compare visual fixture fit, all witness readings, atlas size and time. Check Staff and Approach regressions. A passing bake still needs visual approval and separately authored game integration. If not all witnesses pass, inspect SH/tetrahedral interpolation and local probe coverage before further changes. Do not run GPU trials concurrently with detached visual recovery or terminate Explorer to free VRAM. Use existing locks and guarded native runner; wait until the recovery job is idle or cooperatively paused. Preserve all previous trials and original ledger.

## Current-main reconciliation
The existing mainline `--return-fixture` placement at (6.55, 3.294, 8.55) is preserved exactly, including the `ReturnLuminaire` node name. `--experiment return-fixture` is an equivalent alias; probe16 and bounce6 remain independent scratch-only settings. The earlier alternative coordinate is not promoted and no native evidence is inferred for this reconciled revision.
