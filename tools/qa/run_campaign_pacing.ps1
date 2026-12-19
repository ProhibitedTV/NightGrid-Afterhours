# PowerShell 7, imported project. Run in a fresh shell on an idle GPU.
param(
    [string]$Godot="$env:LOCALAPPDATA/Programs/Godot/4.8-stable/Godot_v4.8-stable_win64_console.exe",
    [ValidateSet('city','helix','port')][string[]]$Routes=@('city','helix','port')
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path "$PSScriptRoot/../..").Path
$series=Join-Path $project ('qa-output/cascadia/people/'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$original=@($env:APPDATA,$env:LOCALAPPDATA,$env:CASCADIA_OUT,$env:CASCADIA_MODE,$env:CASCADIA_QA)
Write-Output "Results in $series"
function Invoke-DriveSample([string]$Route, [bool]$Warm) {
    $out=Join-Path $series ($Route + $(if($Warm){'-warm'}else{''}))
    $env:APPDATA="$out/roaming"
    $env:LOCALAPPDATA="$out/local"
    $env:CASCADIA_OUT=$out
    $env:CASCADIA_MODE='time'
    $env:CASCADIA_QA='isolated'
    if ((Get-PSDrive C).Free -lt 2GB) {throw 'Less than 2 GiB free'}
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    if ($Warm) {
        # Keep the first run's F5 save intact. Reuse only renderer data.
        $dir='roaming/Godot/app_userdata/NIGHTGRID- AFTERHOURS'
        New-Item -ItemType Directory -Path "$out/$dir" | Out-Null
        foreach ($cache in 'shader_cache','vulkan') {
            Copy-Item -LiteralPath "$series/$Route/$dir/$cache" -Destination "$out/$dir" -Recurse
        }
    }
    $options=@('--path','.', '--audio-driver','Dummy','--fullscreen','--resolution','1920x1080',
        '--rendering-method','forward_plus','--rendering-driver','vulkan','--disable-vsync',
        '--script','res://tools/qa/campaign_pacing.gd','--')
    if ($Route -eq 'port') {$options+='--cascadia-assembly'}
    if ($Route -eq 'helix') {$options+='--helix'}
    $busy=Get-CimInstance Win32_Process | Where-Object {
        $_.Name -match 'halo|blender|godot|unreal|afterhours|tag_test|MCC|sapien|eldorado|obs64|reach|campalpha|Cascadia|ffmpeg' -or
        ($_.Name -match 'python|cmd.exe' -and $_.CommandLine -match 'camp.?alpha|halo|render|inference')
    }
    if ($busy) {throw "Conflicting job $($busy.Name)"}
    $proc=Start-Process -FilePath $Godot -WorkingDirectory $project -WindowStyle Hidden -ArgumentList $options -PassThru -RedirectStandardOutput "$out/run.log" -RedirectStandardError "$out/err.log"
    if (!$proc.WaitForExit(255000)) {throw "Check timeout PID $($proc.Id)"}
    Get-Content "$out/run.log" -Tail 5
    $marker=@{city='DRIVE repeat';helix='HELIX walkers=';port='DRIVE SAVE PASS'}
    if ($proc.ExitCode -or !(Select-String -Path "$out/run.log" -SimpleMatch $marker[$Route]) -or
            (Select-String -Path "$out/err.log","$out/run.log" -Pattern 'SCRIPT ERROR|^ERROR:')) {
        throw "Check $out"
    }
}
try {
    foreach ($route in $Routes) {
        Invoke-DriveSample $route $false
        # City resets the traffic and repeats in the same process.
        if ($route -ne 'city') {Invoke-DriveSample $route $true}
    }
} finally {
    $env:APPDATA,$env:LOCALAPPDATA,$env:CASCADIA_OUT,$env:CASCADIA_MODE,$env:CASCADIA_QA=$original
}
