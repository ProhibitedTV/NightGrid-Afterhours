param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Campaign,
    [Parameter(Mandatory=$true)][string]$Revision,
    [switch]$Resume
)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path $Godot).Path
$Root = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$Campaign = [IO.Path]::GetFullPath($Campaign)
if ($Campaign -eq $Root -or $Campaign.StartsWith($Root + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Campaign must be outside checkout' }
if ($Revision -notmatch '^[0-9a-f]{40}$') { throw 'Pin the exact reviewed full revision' }
if ((& git -C $Root rev-parse HEAD).Trim() -ne $Revision -or $LASTEXITCODE -ne 0) { throw 'Checkout must match pinned revision' }
& git -C $Root diff --quiet HEAD -- scripts tools/lighting assets scenes project.godot
if ($LASTEXITCODE -ne 0) { throw 'Tracked production inputs changed; review first' }
$ledgerPath = Join-Path $Campaign 'campaign.json'
$mutex = New-Object Threading.Mutex($false,'Global\NightGridWorkfloorBakeCampaign')
$locked = $false
function Save-Ledger {
    $tmp = $ledgerPath + '.tmp'
    $ledger | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 $tmp
    if (Test-Path $ledgerPath) { [IO.File]::Replace($tmp,$ledgerPath,$ledgerPath+'.previous') }
    else { [IO.File]::Move($tmp,$ledgerPath) }
}
function Hash([string]$Path) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant() }
try {
    $locked = $mutex.WaitOne(0)
    if (!$locked) { throw 'Another workfloor campaign is active' }
    # This mutex only serializes this dispatcher. No other art department
    # GPU tasks may be active; use the existing global dispatcher externally.
    if (@(Get-Process Godot* -ErrorAction SilentlyContinue).Count -gt 0) { throw 'Close existing Godot processes before dispatch' }
    if ($Resume) {
        if (!(Test-Path $ledgerPath)) { throw 'No prior campaign ledger' }
        $ledger = Get-Content -Raw $ledgerPath | ConvertFrom-Json
        if ($ledger.revision -ne $Revision -or $ledger.schema -ne 2 -or $ledger.godot_sha256 -ne (Hash $Godot)) { throw 'Campaign revision or engine changed' }
    } else {
        if (Test-Path $Campaign) { throw 'Use fresh campaign directory or explicit Resume' }
        New-Item -ItemType Directory -Path $Campaign | Out-Null
        $ledger = [ordered]@{schema=2;revision=$Revision;godot_sha256=(Hash $Godot);jobs=@(@(-1,1,2,3,4,13) | ForEach-Object { [ordered]@{floor=$_;status='pending';attempts=@();validated_sha256='';validated_path=''} })}
        Save-Ledger
        $ledger = Get-Content -Raw $ledgerPath | ConvertFrom-Json
    }
    foreach ($job in $ledger.jobs) {
        if ($job.status -eq 'validated-candidate') {
            if (!(Test-Path $job.validated_path) -or (Hash $job.validated_path) -ne $job.validated_sha256) { throw "Floor $($job.floor) accepted manifest changed" }
            $verified = Get-Content -Raw $job.validated_path | ConvertFrom-Json
            $project = Split-Path $job.validated_path
            foreach ($output in $verified.outputs) {
                $file = Join-Path (Join-Path $project 'scenes/synaxis') $output.file
                if (!(Test-Path $file) -or (Hash $file) -ne $output.sha256) { throw "Floor $($job.floor) accepted artifact changed" }
            }
            continue
        }
        if ($job.status -eq 'quality-rejected') { continue }
        $attempt = Join-Path $Campaign ("floor-{0}-attempt-{1}" -f $job.floor,([Guid]::NewGuid().ToString('N')))
        $job.attempts = @($job.attempts) + @($attempt)
        $job.status = 'staging'
        Save-Ledger
        & python (Join-Path $PSScriptRoot 'prepare_workfloor.py') --godot $Godot --level $job.floor --out $attempt
        if ($LASTEXITCODE -ne 0) { $job.status='stage-failed'; Save-Ledger; throw "Floor $($job.floor) stage failed" }
        $job.status = 'baking'
        Save-Ledger
        & powershell.exe -NoProfile -File (Join-Path $PSScriptRoot 'run_pilot.ps1') -Godot $Godot -Project $attempt
        $code=$LASTEXITCODE
        if ($code -eq 42) {
            $job.status='quality-rejected'
            Save-Ledger
            continue
        }
        $validated=Join-Path $attempt 'validated-bake.json'
        if ($code -ne 0 -or !(Test-Path $validated)) { $job.status='infrastructure-failed'; Save-Ledger; throw "Floor $($job.floor) bake infrastructure failed" }
        $job.status='validated-candidate'
        $job.validated_path=$validated
        $job.validated_sha256=Hash $validated
        Save-Ledger
    }
    $ledger.jobs | Select-Object floor,status,validated_path | Format-Table -AutoSize
    if (@($ledger.jobs | Where-Object status -ne 'validated-candidate').Count -gt 0) { exit 42 }
    Write-Host 'All six authored floor candidates validated; visual and runtime approval pending'
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
