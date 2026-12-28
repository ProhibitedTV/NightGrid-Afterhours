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

## Related activities and audio

The Lantern Cup counter reads the price of an espresso from the venue catalog. The optional prepaid coffee is a separate one-time receipt. Closing time, leaving the counter, spending the balance or cancelling before confirmation must leave the tab unpaid. Mara’s new greeting and purchase reaction use the existing caption channel. Temporary caption keys are lantern.next_shift.greeting and lantern.next_shift.purchase. The original café ambience remains on its room player and is released on departure.

At normal effects priority the existing PICKUP one-shot marks a confirmed prepaid coffee or a freight load. DELIVERY marks paid freight and first circuit prizes. DOOR marks taxi pickup and successful drop-off. These play at the player or active vehicle with the existing room routing. There is no additional loop. A restore reattaches the rider or cargo silently. Fare captions, navigation and wallet notices remain available without sound. Taxi requests and thanks remain caption-only. The existing rig walks a checked path around the parked S6 and blends into and out of its seated pose. The fare timer, route and pickup sound wait for the passenger to sit. Boarding can be cancelled and cannot be checkpointed. A blocked exit leaves the fare unpaid and available for another attempt. Run the vehicle job checkpoint smoke with NIGHTGRID_TAXI_CAPTURE set to an absolute output directory on a graphical build for staged boarding and drop-off captures.

The activities regression checks both circuits with scripted 60 Hz position samples, including gate skipping, low condition, abandonment, full-wallet retry, practice and payment after restoring the ledger. This is separate from the Glassline stock vehicle trace. The arcade regression checks cabinet ownership, stale signals, pause release on scene removal, checkpoint restore and street return. For native evidence run tests/arcade_visit_smoke.gd in an isolated profile with -- --connected-campaign --arcade-capture.

## Pursuit and property recovery

Police launches use the existing station registry. The dispatch pass skips any launch whose vehicle envelope intersects the camera frustum and continues through the ranked stations. Existing sight, cooldown, routine patrol and response limits still apply.

Tide Clinic uses the same support, capsule clearance and first-stride checks as sidewalk recovery. Loss of health ends the search and charges at most the balance, up to $100. Only losing all health during a search while driving a titled car with tenancy, more than 24 m from the garage entrance, places a hold. The ledger accepts a hold only for a unique owned title with an available garage. The original vehicle remains in place. There is no animated tow or arrest sequence.

Garage clearance checks the registered fleet and the physics space before taking the $75 release and recovery payment. Refusing a sale or an entry, showing a release quote, charging, and the clinic notice use the existing text notification channel. No new spoken line or loop is introduced. The existing dispatcher, radio, vehicle door, engine and regional ambience continue through the normal world owners. If sound is muted the wanted meter, recovery notice, title status and garage controls remain usable.

The pursuit recovery test uses a title and cash fixture, incident reports, real acceleration and simulated health loss. Set NIGHTGRID_PURSUIT_CAPTURE to a new absolute folder for Windows screenshots, search samples and frame intervals. Saved wanted data is checked through the test writer. Player-facing save restrictions during a search are unchanged.

## Reproduction

Run tests/payroll_case_smoke.gd, tests/lantern_checkpoint_smoke.gd and tests/starter_garage_smoke.gd with Godot 4.8 from the project root. The tests shorten travel by setting positions. The housing test uses actual mission earnings. The vehicle test supplies title funds and damage to isolate transactions. Set NIGHTGRID_PAYROLL_CAPTURE or NIGHTGRID_LANTERN_CAPTURE to an absolute output directory only for rendered runs.

The driveway round trip uses the stock Kestrel and normal driving and walking controls. Use a disposable user data path containing lantern-garage-driveway. Run tools/qa/lantern_garage_driveway_smoke.gd with -- --roundtrip --render-driveway for a native frame interval sample. The two flags opt into the return leg and rendered mode. The sample covers the drive, walk and return, excludes loading and reports wall time between rendered frames.


The Windows proof harness also supports CASCADIA_MODE=payroll in a disposable isolated profile. It begins after the opening, uses the real referral and prepaid coffee actions, signs with the Sounding Board, saves at free check-in, performs a scene reload, takes the certified route, pays the deposit and saves at the desk. Expected ending balance is $71. It supplies positions and the time of day, with no currency grant.
