# Art Department bulk delivery

Use the existing Factory clone, with a dedicated Git worktree. Do not start another generation run. First ensure the GPU/production queue is idle. From Windows CMD:

    cd /d "%USERPROFILE%\Desktop\NightGrid-Factory"
    git fetch origin tools/anubis-private-asset-mirror
    git worktree add -b assets/anubis-baked-library "%USERPROFILE%\Desktop\NightGrid-Asset-Handoff" FETCH_HEAD
    cd /d "%USERPROFILE%\Desktop\NightGrid-Asset-Handoff"
    powershell -NoProfile -ExecutionPolicy Bypass -File tools/asset_refinement/publish_anubis_library.ps1

Preview reports every batch discovered, without copying or uploading. Then run the same command with -Publish to copy validated runtime files, commit and push each batch. If a push fails, rerun from the same worktree; previously committed batches are verified and skipped. If a commit fails and leaves uncommitted files, inspect and preserve them before resuming. No force pushes or raw NAS cache transfers. The shared library branch remains separate from main; select actual production derivatives into game scenes on integration branches. Do not merge the entire warehouse into runtime exports. Each batch's inventory.json records hashes, counts, exclusions and technical evidence. This first tool covers 1024-size refined prop and material reports; other modalities and sizes require separate intake. Commercial eligibility is creator-confirmed; final artistic review and public release acceptance remain independent.

The remote branch will be public in the existing public repository. Run -Publish only for batches you are authorized to redistribute; model weights and raw concepts are not included. If any specific batch has a rights exception, do not publish it until resolved.
