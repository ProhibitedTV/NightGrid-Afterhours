# Mara’s referral and the payroll case

The first delivery remains a QuotaDrop order. Night Shift Contact supplies the referral receipt. Wrong Package starts only after Mara pays. Players can keep doing other work throughout both chapters. The [playtest guide](CASCADIA_WINDOWS_PLAYTEST.md) covers controls and locations.

## Choices and checkpoints

The journal and phone resolve the same civic site IDs against the current opening hours and entrance coordinates. A case pin follows the next stop until a manual pin or another route replaces it. Set the case aside to drop its own pin. Retry starts at the first unpaid chapter. Leaving an address does not abandon the case.

| Permanent agreement | Destination for Loose Ends | Partner’s use for the original timecards |
| --- | --- | --- |
| Switchyard Mutual | Union Distribution | Edda claims wages from a bond while protecting the crew’s names. |
| The Sounding Board | South Bus Works | Yuri reads the hours to riders on the last bus run. |
| Low Ledger | Cold Chain 09 | Rook follows the contractor’s account to a customer. |

The optional version 1 payroll_case field stores the step, partner and route selection. The progression ledger owns the signing and delivery receipts. Each signed agreement unlocks only that partner’s retrieval job and gives 20 points in their scene. Delivery adds 30, so the partner’s written reply is available at Respected. All scene scores cap at 100. The journal derives the rank and text from receipts, even after a chapter retry. Missing case data on an older slot is valid only without case receipts.

## Budget on the certified route

| Event | Cash change | Balance with no other transactions |
| --- | ---: | ---: |
| Synaxis severance | +75 | 75 |
| First meal delivered | +20 | 95 |
| Return to Mara | +100 | 195 |
| Sign one agreement | +70 | 265 |
| Deliver the originals | +120 | 385 |
| Lantern Court deposit | −296 | 89 |

A recovery fee or spending can put the deposit out of reach. Continue taking courier work or other paid jobs. The garage charges $75 to recover an owned car, only after checking the bay. A car already parked there costs nothing. Title purchases, recovery and repair remain separate transactions.

## Sound and text

The written journal is the canonical text source in scripts/payroll_case.gd. The letters and alternative endings are text only in this playtest. They have no approved recordings. Any future spoken versions need new Anubis line IDs per partner, cast and rights review, caption parity and listening review.

| Existing event | Trigger | Playback and fallback |
| --- | --- | --- |
| PICKUP | collect, stamp, authorized pickup or witnessed taking | One local effects event at the player, with the current room mix. The journal records the next objective. |
| DELIVERY | Successful signing or final handoff | One local effects event at normal priority. The journal shows the agreement or outcome and the wallet records payment. |
| THEFT | Take the packet at Bo’s staffed desk | Existing wanted and dispatch response. The journal explains why the partner will not accept it during a search. |
| DOOR | Toggle Lantern Court entry | Existing positional hinge event, ordinary indoor mix after entry. The physical door remains usable when muted. |

No added loops, network audio, voice generation or new assets. Tests check trigger state with a dummy audio device. Listening and physical controller review remain separate.

## Reproduction

Run tests/payroll_case_smoke.gd, tests/lantern_checkpoint_smoke.gd and tests/starter_garage_smoke.gd with Godot 4.8 from the project root. The tests shorten travel by setting positions. The housing test uses actual mission earnings. The vehicle test supplies title funds and damage to isolate transactions. Set NIGHTGRID_PAYROLL_CAPTURE or NIGHTGRID_LANTERN_CAPTURE to an absolute output directory only for rendered runs.

The driveway round trip uses the stock Kestrel and normal driving and walking controls. Use a disposable user data path containing lantern-garage-driveway. Run tools/qa/lantern_garage_driveway_smoke.gd with -- --roundtrip --render-driveway for a native frame interval sample. The two flags opt into the return leg and rendered mode. The sample covers the drive, walk and return, excludes loading and reports wall time between rendered frames.
