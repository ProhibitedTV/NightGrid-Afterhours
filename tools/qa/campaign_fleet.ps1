param(
    [ValidateSet('export','verify','capture','audit')][string]$Mode='verify',
    [string]$Godot='godot',
    [switch]$City,
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Run='campaign-replay'
)
# Use the ordinary Windows preset. Never dispatch a test into a live save slot.
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$qa=Join-Path $root 'qa-output/campaign'
$build=Join-Path $qa 'build'
if($City){$build=Join-Path $root 'qa-output/city/Campaign'}
$exe=Join-Path $build 'NightGrid-Afterhours.exe'
New-Item -ItemType Directory -Force -Path $build | Out-Null
New-Item -ItemType File -Force -Path (Join-Path $qa '.gdignore') | Out-Null
if($Mode -eq 'export'){
    & $Godot --headless --path $root --export-release 'Windows Desktop' $exe
    if($LASTEXITCODE -or !(Test-Path "$build/NightGrid-Afterhours.pck")){throw 'Windows export failed'}
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Play NightGrid.cmd') -Destination $build
    Get-FileHash -LiteralPath $exe,"$build/NightGrid-Afterhours.pck"
    return
}
if(!(Test-Path $exe)){throw 'Run export first'}
$out=Join-Path $qa $Run
$log=Join-Path $out "$Mode.log"
$old=@($env:APPDATA,$env:LOCALAPPDATA,$env:CAMPAIGN_FLEET_STILLS)
try {
    $env:APPDATA=Join-Path $out 'roaming'
    $env:LOCALAPPDATA=Join-Path $out 'local'
    $env:CAMPAIGN_FLEET_STILLS=$null
    New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $options=@('--log-file',('"{0}"' -f $log),'--audio-driver','Dummy','--quit-after','4800')
    if($Mode -eq 'capture'){
        $busy=Get-CimInstance Win32_Process | Where-Object {
            ($_.Name -match 'halo|blender|godot|unreal|tag_test|MCC|sapien|eldorado|obs64|reach|campalpha|Cascadia|NightGrid-Afterhours' -and $_.CommandLine -notmatch '--headless') -or
            ($_.Name -match 'python|ffmpeg|cmd.exe' -and $_.CommandLine -match 'camp.?alpha|halo|render')
        }
        if($busy){throw "Other game or renderer active - $($busy.Name)"}
        $env:CAMPAIGN_FLEET_STILLS=$out
        $options+=@('--resolution','1920x1080','--fullscreen','--rendering-method','forward_plus','--rendering-driver','vulkan')
    } else {
        $options+=@('--headless','--fixed-fps','60')
    }
    $marker='CAMPAIGN FLEET PASS'
    if($Mode -eq 'audit'){
        $options+=@('--','--verify-public-pck')
        $marker='PUBLIC_PCK PASS'
    } else {
        $options+=@('--','--verify-campaign-fleet')
    }
    $proc=Start-Process -FilePath $exe -ArgumentList $options -WorkingDirectory $build -WindowStyle Hidden -PassThru
    if(!$proc.WaitForExit(260000)){throw "Inspect process $($proc.Id) for timeout"}
    if ($proc.ExitCode -ne 0 -or !(Select-String -Path $log -SimpleMatch $marker) -or
        (Select-String -Path $log -Pattern '^ERROR:|SCRIPT ERROR:')){throw "Replay failed. See $log"}
    if($Mode -eq 'capture' -and @(Select-String -Path $log -Pattern '^CAPTURE .+ \(1920, 1080\)').Count -lt 22){throw "Check captures in $out"}
    Get-Content $log -Tail 4
} finally {
    $env:APPDATA=$old[0]
    $env:LOCALAPPDATA=$old[1]
    $env:CAMPAIGN_FLEET_STILLS=$old[2]
}
