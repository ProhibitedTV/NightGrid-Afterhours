param(
    [ValidateSet('export','audit','time','road','cockpit','capture','fleet','proving','recall','habitat','restore','boot')]
    [string]$Mode='audit',
    [string]$Godot='godot',
    [ValidateSet('build','coachwork','driver')][string]$BuildFolder='build',
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Run='first'
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Set-Location $root
$base=Join-Path $root 'qa-output/cascadia'
$build=Join-Path $base "$BuildFolder/Cascadia.exe"
$out=Join-Path $base $Run
New-Item -ItemType Directory -Force -Path "$base/$BuildFolder",$out | Out-Null
New-Item -ItemType File -Force -Path "$base/.gdignore" | Out-Null
if ($Mode -eq 'export') {
    # asset_refinement is intentionally .gdignored. Ship precisely its source
    # JSON as a non-resource, only via the Assembly preset.
    Copy-Item tools/asset_refinement/regional_concept.json cascadia_region.json
    & $Godot --headless --path . --export-release 'Cascadia Assembly' $build *> "$base/export.log"
    if ($LASTEXITCODE -or !(Test-Path "$base/$BuildFolder/Cascadia.pck")) {throw "See $base/export.log"}
    Get-FileHash "$base/$BuildFolder/Cascadia.*"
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
if ($Mode -in 'proving','recall') {
    $options+=@('--headless','--fixed-fps','60','--quit-after','4200')
} elseif ($Mode -eq 'audit') {
    $options+=@('--headless','--quit-after','150')
} else {
    $busy=Get-CimInstance Win32_Process | Where-Object {
        $_.Name -match 'halo|blender|godot|unreal|tag_test|MCC|sapien|eldorado|obs64|reach|campalpha|Cascadia' -and $_.CommandLine -notmatch '--headless'
    }
    if ((Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'python|ffmpeg|cmd.exe' -and $_.CommandLine -match 'camp.?alpha|halo|render' })) {throw 'Conflicting render detected'}
    if ($busy) {throw "Other renderer active: $($busy.Name)"}
    $options+=@('--resolution','1920x1080','--fullscreen','--disable-vsync')
}
if ($Mode -eq 'boot') {
    $options=@('--log-file',('"{0}"' -f $log),'--audio-driver','Dummy')
}
$proc=Start-Process -FilePath $build -ArgumentList $options -WindowStyle Hidden -PassThru
if (!$proc.WaitForExit(270000)) {throw "Verify manually, timeout PID $($proc.Id)"}
Get-Content $log -Tail 18
$expect=@{fleet='FLEET PASS';proving='PROVING PASS';recall='RECALL PASS';habitat='HABITAT PASS';boot='BOOT PASS';audit='failures=0';time='DRIVE SAVE PASS';road='DRIVE SAVE PASS';cockpit='DRIVE SAVE PASS';capture='DRIVE SAVE PASS';restore='RESTORE PASS'}
if (!(Select-String -Path $log -SimpleMatch $expect[$Mode])) {throw "Missing acceptance marker in $log"}
if ($proc.ExitCode -ne 0 -or (Select-String -Path $log -Pattern 'SCRIPT ERROR:|^ERROR:')) {throw "Check $log"}
