# Private Windows creator build runner

After recovering and committing unique local integration work, stage the four reviewed NAS candidates with tools/stage_creator_cast.ps1. Preserve existing generated audio; this tool does not synthesize anything. Requires the strict office smoke (#510) and packaged verifier (#511) on the same checkout. Use the native Windows Godot 4.7.2 console executable and installed export templates.

    python tools/build_creator_playtest.py --godot "C:/path/to/Godot_v4.7.2-stable_win64_console.exe" --out "D:/private-playtests/new-candidate"

Use a new destination outside the checkout. The runner rejects dirty source and existing destinations, verifies offline audio contracts and required existing radio clips, imports, runs the strict cast installation smoke, temporarily stamps the exact source revision, exports, restores build-info bytes, and verifies actual packaged candidate hashes. It records logs, identity, candidate hashes, credits and payload checksums. No automatic asset generation, Git reset, public upload, or release promotion. Failed runs preserve the partial output and logs; choose a different new output directory on retry.

A clean source requirement means commit or otherwise preserve reviewed local edits first; never discard them just to satisfy the runner. The ignored private candidate binaries remain outside Git. Voice/SFX verification does not imply complete newly authored dialogue or human listening approval. A successful runner is not native gameplay or frame-time acceptance; test the delivered executable manually with a backed-up test profile, capture Chapter One and optional encounter evidence, and inspect RTX 3060 frame pacing.

Audio verification also runs the same imported playback smoke scripts as Windows CI, including bank counts and loop/fallback behavior. A private creator package must have nonempty voice and SFX banks. The manifest records the verified source voice count and individual SFX IDs and review flags; missing cues can still use existing fallback and no full coverage or human approval is implied. The repository baseline for this change contains 86 voice take records and 37 staged SFX WAVs; use the actual verifier counts for the delivered checkout rather than hard-coding this snapshot.

## Protect normal game progress during creator QA

Launch the delivered Windows executable with `.\NightGrid-Afterhours.exe -- --creator-qa-save`. Title and pause menus identify the separate QA slot; Continue, Load and Save use `user://saves/afterhours_creator_qa_slot.json` instead of the normal slot. Both slots use canonical save schema v2; older v1 saves remain rejected without automatic migration or deletion. Settings and evidence share the user directory; back up valuable saves before testing. Native QA remains required.
