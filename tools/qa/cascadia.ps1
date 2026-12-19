param(
    [ValidateSet('export','audit','time','road','cockpit','capture','fleet','proving','recall','habitat','restore','boot')]
    [string]$Mode='audit',
    [string]$Godot='godot',
    [ValidateSet('build','coachwork','driver','city','unified')][string]$BuildFolder='build',
    [switch]$SimulationOnly,
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Run='first'
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Set-Location $root
$base=Join-Path $root 'qa-output/cascadia'
$folder=Join-Path $base $BuildFolder
if ($BuildFolder -eq 'city') {$folder=Join-Path $root 'qa-output/city/Cascadia'}
$stem='Cascadia'
$preset='Cascadia Assembly'
if ($BuildFolder -eq 'unified') {
    $stem='NightGrid-Afterhours'
    $preset='Cascadia World'
}
$build=Join-Path $folder "$stem.exe"
$out=Join-Path $base $Run
New-Item -ItemType Directory -Force -Path $folder,$out | Out-Null
New-Item -ItemType File -Force -Path "$base/.gdignore" | Out-Null
if ($Mode -eq 'export') {
    # asset_refinement is intentionally .gdignored. Ship precisely its source
    # JSON as a non-resource in the two presets with regional roads.
    Copy-Item tools/asset_refinement/regional_concept.json cascadia_region.json
    & $Godot --headless --path . --export-release $preset $build *> "$base/export.log"
    if ($LASTEXITCODE -or !(Test-Path "$folder/$stem.pck")) {throw "See $base/export.log"}
    if ($BuildFolder -eq 'city') {Copy-Item -LiteralPath "$PSScriptRoot/Play Motor Pool.cmd" -Destination "$folder/Play Cascadia.cmd"}
    Get-FileHash "$folder/$stem.*"
    exit
}
$env:APPDATA=Join-Path $out 'roaming'
$env:LOCALAPPDATA=Join-Path $out 'local'
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$env:CASCADIA_QA='isolated'
$env:CASCADIA_MODE=$Mode
$env:CASCADIA_OUT=$out
$log=Join-Path $out "$Mode.log"
$options=@('--audio-driver','Dummy','--log-file',('"{0}"' -f $log))
if ($SimulationOnly -and $Mode -notin 'time','road','restore') {throw 'SimulationOnly supports time, road or restore'}
if ($SimulationOnly) {
    Write-Host 'Fixed-step simulation only. Discard frame times for performance comparisons.'
    $options+=@('--headless','--fixed-fps','60','--quit-after','12400')
} elseif ($Mode -in 'proving','recall') {
    $options+=@('--headless','--fixed-fps','60','--quit-after','4200')
} elseif ($Mode -eq 'audit') {
    $options+=@('--headless','--fixed-fps','60','--quit-after','420')
} else {
    $busy=Get-CimInstance Win32_Process | Where-Object {
        $_.Name -match 'halo|blender|godot|unreal|tag_test|MCC|sapien|eldorado|obs64|reach|campalpha|Cascadia|NightGrid-Afterhours' -and $_.CommandLine -notmatch '--headless'
    }
    if ((Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'python|ffmpeg|cmd.exe' -and $_.CommandLine -match 'camp.?alpha|halo|render' })) {throw 'Conflicting render detected'}
    if ($busy) {throw "Other renderer active: $($busy.Name)"}
    $options+=@('--resolution','1920x1080','--fullscreen','--disable-vsync')
}
if ($Mode -eq 'boot') {
    $options=@('--log-file',('"{0}"' -f $log),'--audio-driver','Dummy')
}
if ($BuildFolder -eq 'unified') { $options+=@('--','--cascadia-assembly') }
$proc=Start-Process -FilePath $build -ArgumentList $options -WindowStyle Hidden -PassThru
if (!$proc.WaitForExit(270000)) {throw "Verify manually, timeout PID $($proc.Id)"}
Get-Content $log -Tail 18
$expect=@{fleet='FLEET PASS';proving='PROVING PASS';recall='RECALL PASS';habitat='HABITAT PASS';boot='BOOT PASS';audit='AUDIT pairs=42 directed=16';time='DRIVE SAVE PASS';road='DRIVE SAVE PASS';cockpit='DRIVE SAVE PASS';capture='DRIVE SAVE PASS';restore='RESTORE PASS'}
if (!(Select-String -Path $log -SimpleMatch $expect[$Mode])) {throw "Missing acceptance marker in $log"}
if ($Mode -eq 'audit' -and !(Select-String -Path $log -Pattern '^AUDIT .*failures=0 ')){throw 'Road audit incomplete'}
if ($proc.ExitCode -ne 0 -or (Select-String -Path $log -Pattern 'SCRIPT ERROR:|^ERROR:')) {throw "Check $log"}
