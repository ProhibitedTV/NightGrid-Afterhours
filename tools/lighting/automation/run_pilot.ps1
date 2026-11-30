param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Project,
    [int]$TimeoutSeconds=1200,
    [switch]$ResumeCapture
)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path $Godot).Path
$Project = (Resolve-Path $Project).Path
if (!(Test-Path (Join-Path $Project 'nightgrid_bake_pilot.marker'))) { throw 'Not an isolated pilot' }
$hasBake = Test-Path (Join-Path $Project 'bake-result.json')
if (!$ResumeCapture -and $hasBake) { throw 'Use a fresh pilot directory' }
if ($ResumeCapture -and !$hasBake) { throw 'No existing bake result to resume' }
if ($ResumeCapture -and (Test-Path (Join-Path $Project 'validated-bake.json'))) { throw 'Already validated; preserve existing evidence' }
$inputs = Get-Content -Raw (Join-Path $Project 'inputs.json') | ConvertFrom-Json
$scenes = @{reception='tools/lighting/synaxis_reception_bake.tscn'; 'synaxis-ground'='scenes/synaxis/ground_envelope.tscn'; 'synaxis-campus'='scenes/synaxis/ground_envelope.tscn'; 'synaxis-workfloor'='scenes/synaxis/workfloor.tscn'}
if (!$scenes.ContainsKey($inputs.profile) -or $scenes[$inputs.profile] -ne $inputs.scene) { throw 'Unknown lighting profile' }
if ($ResumeCapture -and $inputs.profile -notin @('synaxis-campus','synaxis-workfloor')) { throw 'ResumeCapture supports campus and workfloor' }
$workfloor = $inputs.profile -eq 'synaxis-workfloor'
$validator = if ($workfloor) { 'validate_synaxis_workfloor.gd' } else { 'validate_synaxis_campus.gd' }
$capture = if ($workfloor) { 'capture_synaxis_workfloor.gd' } else { 'capture_synaxis_campus.gd' }
$passMarker = if ($workfloor) { 'WORKFLOOR_INPUT PASS' } else { 'CAMPUS_BAKE_INPUT PASS' }
$source = Join-Path $Project $inputs.scene
function Measure-Sha256([string]$Path) {
    $file = [IO.File]::OpenRead($Path)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($file)).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose(); $file.Dispose() }
}
$sceneHash = Measure-Sha256 $source
if (!$ResumeCapture -and $sceneHash -ne $inputs.unbaked_scene_sha256) { throw 'Isolated scene changed after staging' }
$version = & $Godot --version
if ($version -notmatch '^4\.7\.2([.\-+]|$)') { throw "Godot 4.7.2 required: $version" }
function Assert-Resources {
    $line = @(& nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits)
    if ($LASTEXITCODE -ne 0 -or $line.Count -ne 1) { throw 'Missing single GPU temperature telemetry' }
    $temp = 0.0
    if (![double]::TryParse($line[0].Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$temp) -or $temp -le 0 -or $temp -ge 85) { throw "Unsafe GPU temperature: $line" }
    foreach ($drive in @('C','Z')) {
        $d = Get-PSDrive -Name $drive
        $reserve = if ($drive -eq 'C') { 25GB } else { 10GB }
        if ($null -eq $d.Free -or $d.Free -lt $reserve) { throw "Drive $drive reserve breached" }
    }
}
function Run-Guarded([string]$Name,[string]$Arguments) {
    Assert-Resources
    $proc = Start-Process -FilePath $Godot -ArgumentList $Arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $Project "$Name.stdout.log") -RedirectStandardError (Join-Path $Project "$Name.stderr.log")
    try {
        # Retain the OS handle before polling; Windows PowerShell can otherwise
        # return a null ExitCode after a redirected process terminates.
        $null = $proc.Handle
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while (!$proc.HasExited) {
            if ($clock.Elapsed.TotalSeconds -gt $TimeoutSeconds) { throw "$Name timeout" }
            Assert-Resources
            Start-Sleep -Seconds 5
            $proc.Refresh()
        }
        $proc.WaitForExit()
        $code = $proc.ExitCode
        if ($null -eq $code) { throw "$Name exited but its exit code is unavailable; inspect logs" }
        if ($Name -eq 'capture' -and $code -eq 42) {
            Assert-Resources
            Write-Host 'Native lighting quality rejected; keeping the isolated candidate for diagnosis'
            exit 42
        }
        if ($code -ne 0) { throw "$Name failed: $code" }
        Write-Host "$Name completed (exit $code)"
    } finally {
        if (!$proc.HasExited) { Stop-Process -Id $proc.Id -Force; $proc.WaitForExit() }
        $proc.Dispose()
    }
}
if (!$ResumeCapture) {
# Import dependencies before activating the editor-only experimental plugin.
$cfg = Join-Path $Project 'project.godot'
$enabled = Get-Content -Raw $cfg
$disabled = $enabled.Replace('enabled=PackedStringArray("res://addons/nightgrid_bake/plugin.cfg")','enabled=PackedStringArray()')
$disabled | Set-Content -Encoding ASCII $cfg
Run-Guarded 'initial-import' "--headless --editor --path `"$Project`" --import"
if ($inputs.profile -in @('synaxis-campus','synaxis-workfloor')) {
    Run-Guarded 'capture-parse' "--headless --path `"$Project`" --check-only --script res://tools/lighting/$capture"
    Run-Guarded 'validate-input' "--headless --path `"$Project`" --script res://tools/lighting/$validator"
    if (!(Select-String -Quiet -SimpleMatch $passMarker (Join-Path $Project 'validate-input.stdout.log'))) { throw 'Missing independent campus input marker' }
}
$enabled | Set-Content -Encoding ASCII $cfg
# Native editor, not headless bake. The pilot plugin saves and exits.
Run-Guarded 'bake' "--editor --path `"$Project`" --rendering-method forward_plus --rendering-driver vulkan --language en"
}
$result = Get-Content -Raw (Join-Path $Project 'bake-result.json') | ConvertFrom-Json
if ($result.status -ne 'candidate-only' -or $result.scene -ne $inputs.scene -or $result.users -ne $inputs.receivers -or $result.renderer -ne 'forward_plus') { throw 'Invalid bake result' }
# Disable the experimental editor plugin before independently importing and checking.
$cfg = Join-Path $Project 'project.godot'
(Get-Content -Raw $cfg).Replace('enabled=PackedStringArray("res://addons/nightgrid_bake/plugin.cfg")','enabled=PackedStringArray()') | Set-Content -Encoding ASCII $cfg
if (!$ResumeCapture) { Run-Guarded 'import' "--headless --editor --path `"$Project`" --import" }
$evidence = Join-Path $Project 'evidence'
if ($ResumeCapture) {
    if (Test-Path $evidence) { $evidence = Join-Path $Project ('evidence-retry-' + [Guid]::NewGuid().ToString('N')) }
    Run-Guarded 'capture-parse' "--headless --path `"$Project`" --check-only --script res://tools/lighting/$capture"
}
if ($inputs.profile -in @('synaxis-campus','synaxis-workfloor')) {
    Run-Guarded 'validate' "--headless --path `"$Project`" --script res://tools/lighting/$validator -- --baked"
    if (!(Select-String -Quiet -SimpleMatch $passMarker (Join-Path $Project 'validate.stdout.log'))) { throw 'Missing independent campus baked marker' }
    Run-Guarded 'capture' "--path `"$Project`" --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tools/lighting/$capture -- `"$evidence`""
} else {
    Run-Guarded 'validate' "--headless --path `"$Project`" --script res://tools/lighting/validate_synaxis_reception.gd -- $($inputs.profile)"
    if (!(Select-String -Quiet -SimpleMatch 'SYNAXIS_RECEPTION_LIGHTMAP_INPUT PASS' (Join-Path $Project 'validate.stdout.log'))) { throw 'Missing independent validation marker' }
    Run-Guarded 'capture' "--path `"$Project`" --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tools/lighting/capture_synaxis_reception_bake.gd -- `"$evidence`" $($inputs.profile)"
}
if (!(Test-Path (Join-Path $evidence 'pilot.json'))) { throw 'Native matched image/probe comparison did not pass' }
$prefix = [IO.Path]::GetFileNameWithoutExtension($source)
$atlas = @(Get-ChildItem (Split-Path $source) -File | Where-Object { $_.BaseName.StartsWith($prefix) -and $_.Extension -in '.exr','.lmbake','.tscn' })
if (!($atlas | Where-Object Extension -eq '.exr') -or !($atlas | Where-Object Extension -eq '.lmbake')) { throw 'Missing new atlas files' }
$records = @($atlas | ForEach-Object { @{file=$_.Name; bytes=$_.Length; sha256=(Measure-Sha256 $_.FullName)} })
@{status='candidate-only';engine="$version";result=$result;outputs=$records;visual_review='pending';evidence=(Split-Path $evidence -Leaf);capture_resumed=[bool]$ResumeCapture} | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $Project 'validated-bake.json')
Write-Host "Native bake validated; inspect $Project"
