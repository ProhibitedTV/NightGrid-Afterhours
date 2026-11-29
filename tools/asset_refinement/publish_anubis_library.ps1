# Run inside the dedicated asset-library worktree, never the active game checkout.
# The Windows Git executable uses the existing credential helper. WSL only reads NAS data.
[CmdletBinding()]
param([switch]$Publish)
$ErrorActionPreference = 'Stop'
$branch = 'assets/anubis-baked-library'
function Git-Run {
    & git --no-pager @args
    if ($LASTEXITCODE -ne 0) { throw "git failed: $args" }
}
function Nas-Run {
    param([string]$Command)
    & wsl.exe -d Ubuntu -u root -- bash -lc $Command
    if ($LASTEXITCODE -ne 0) { throw "NAS operation failed: $Command" }
}
if ((Git-Run branch --show-current) -ne $branch) { throw "Use dedicated branch $branch" }
if (Git-Run status --porcelain --untracked-files=all) { throw 'Worktree is dirty; preserve and review existing work before resuming.' }
$nas = '/mnt/z/NightGrid-Afterhours/Visual'
$prefix = 'asset-library/anubis'
$setup = 'set -e; source tools/asset_refinement/anubis_nas.sh; ensure_anubis_nas;'
$listing = Nas-Run "$setup python3 tools/asset_refinement/export_anubis_library.py --library $nas --list"
$batches = @($listing | Where-Object { $_ -match '^[A-Za-z0-9][A-Za-z0-9_.-]*$' -and $_ -notmatch '\.\.' })
if (!$batches.Count) { throw 'No baked batches found.' }
Write-Host "Discovered $($batches.Count) batches: $($batches -join ', ')"
if ($Publish) {
    # Push any existing local committed work first. Normal fast-forward only.
    Git-Run push origin "HEAD:refs/heads/$branch"
}
$failed = @()
foreach ($batch in $batches) {
    $dest = "$prefix/$batch"
    if (Test-Path -LiteralPath $dest) {
        $manifest = Get-Content -LiteralPath "$dest/inventory.json" -Raw | ConvertFrom-Json
        if ($manifest.batch -ne $batch) { throw "Wrong existing batch: $batch" }
        foreach ($row in $manifest.files) {
            $file = Join-Path $dest $row.path
            if (!(Test-Path -LiteralPath $file) -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $row.sha256) {
                throw "Existing batch failed checksum: $file"
            }
        }
        Write-Host "Already exported: $batch ($($manifest.candidate_count) candidates)"
        continue
    }
    $flags = if ($Publish) { '--execute' } else { '' }
    try {
        Nas-Run "$setup flock -n /root/.local/share/nightgrid-visual-py311/production-dispatch.lock python3 tools/asset_refinement/export_anubis_library.py --library $nas --batch $batch --out $dest $flags"
    } catch {
        Write-Warning "Batch $batch failed validation/export: $_"
        $failed += $batch
        continue
    }
    if (!$Publish) { continue }
    # Keep the library out of Godot's import scanner if this branch is opened.
    if (!(Test-Path -LiteralPath "$prefix/.gdignore")) {
        New-Item -ItemType File -Path "$prefix/.gdignore" | Out-Null
    }
    Git-Run add -- "$dest" "$prefix/.gdignore"
    Git-Run diff --cached --shortstat
    Git-Run commit -m "Art Department: deliver baked batch $batch"
    Git-Run push origin "HEAD:refs/heads/$branch"
    Write-Host "DELIVERED $batch $(Git-Run rev-parse HEAD)"
}
if ($failed.Count) { throw "Some batches were not delivered: $($failed -join ', '). Successful commits are preserved. Review errors before retrying." }
Write-Host 'Handoff finished. Read inventory.json for skipped records; integration and packaging are separate.'
