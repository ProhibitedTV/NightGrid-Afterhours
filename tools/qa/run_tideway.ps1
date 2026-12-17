# Run from an imported Godot 4.8 checkout. All profiles and results are private.
[CmdletBinding()]
param(
    [string]$Godot = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe",
    [ValidateSet('Proof','Pair','Drive','Photos','Stills','Trace','Compare')][string]$Mode = 'Proof',
    [switch]$Reference,
    [switch]$Cull,
    [switch]$Canopy,
    [string]$OutputRoot = (Join-Path ([IO.Path]::GetTempPath()) 'nightgrid-tideway')
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$run = Join-Path $OutputRoot ("{0}-{1}" -f $Mode,(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $run | Out-Null
$run = (Resolve-Path -LiteralPath $run).Path
Write-Output "Tideway output $run"
$original = @($env:APPDATA,$env:LOCALAPPDATA,$env:TIDEWAY_OUT)
function Invoke-TidewayCheck([string]$Label, [string]$Script, [string[]]$Flags) {
    $env:TIDEWAY_OUT = Join-Path $run $Label
    New-Item -ItemType Directory -Path $env:TIDEWAY_OUT | Out-Null
    $options = @('--path',$project)
    if ($Mode -eq 'Proof') {
        $options += @('--headless','--fixed-fps','60')
    } else {
        # Recheck before each process, including the second half of a pair.
        $busy = Get-CimInstance Win32_Process | Where-Object {
            $_.Name -match 'halo|blender|godot|unreal|afterhours|tag_test|MCC|sapien|eldorado|obs64|reach|campalpha' -or
            ($_.Name -match 'python|ffmpeg|cmd.exe' -and $_.CommandLine -match 'camp.?alpha|halo|render')
        }
        if ($busy) { throw "Deferred GPU run. Active processes include $($busy.Name -join ', ')" }
        $options += @('--rendering-method','forward_plus','--rendering-driver','vulkan','--audio-driver','Dummy',
            '--disable-vsync','--fullscreen','--resolution','1920x1080')
    }
    $options += @('--script',"res://tools/qa/$Script.gd",'--') + $Flags
    $log = Join-Path $run "$Label.log"
    if ($Mode -in @('Trace','Compare')) {
        $prior = @{}
        Get-Process | ForEach-Object { $prior[$_.Id] = $_.CPU }
        $start = Get-Date
    }
    & $Godot @options 2>&1 | Tee-Object -FilePath $log
    if ($Mode -in @('Trace','Compare')) {
        $duration = ((Get-Date)-$start).TotalSeconds
        Get-Process | Where-Object { $prior.ContainsKey($_.Id) -and $_.CPU -gt $prior[$_.Id] } |
            Select-Object ProcessName,@{Name='CPUSeconds';Expression={$_.CPU-$prior[$_.Id]}},@{Name='WindowSeconds';Expression={$duration}} |
            Sort-Object CPUSeconds -Descending | Select-Object -First 10 |
            Export-Csv (Join-Path $env:TIDEWAY_OUT 'contention.csv')
    }
    if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern '^ERROR:|SCRIPT ERROR:')) {
        throw "Tideway $Label failed. See $log"
    }
}
try {
    $env:APPDATA = Join-Path $run 'quay-placement-audit'
    $env:LOCALAPPDATA = Join-Path $run 'local'
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $pilot = @('--tideway-pilot')
    if ($Canopy) { $pilot += '--quay-canopy' }
    if ($Cull) { $pilot += '--quay-cull' }
    if ($Reference) {
        if ($Mode -eq 'Compare') { throw 'Compare already runs both variants' }
        $pilot += '--tideway-reference'
    }
    switch ($Mode) {
        Proof {
            Invoke-TidewayCheck 'walk-drive' 'tideway_proof' $pilot
            Invoke-TidewayCheck 'restore' 'tideway_proof' ($pilot + '--tideway-restore')
        }
        Pair {
            Invoke-TidewayCheck 'baseline' 'tideway_review' @()
            Invoke-TidewayCheck 'pilot' 'tideway_review' $pilot
        }
        Compare {
            # Reverse the first comparison and then reverse again in the same profile.
            foreach ($case in '1-candidate','2-reference','3-reference','4-candidate') {
                $treatment = $pilot + @('--tideway-drive','--tideway-trace')
                if ($case.EndsWith('reference')) { $treatment += '--tideway-reference' }
                Invoke-TidewayCheck $case 'tideway_proof' $treatment
            }
        }
        Trace {
            foreach ($case in 'first','warm') {
                Invoke-TidewayCheck $case 'tideway_proof' ($pilot + @('--tideway-drive','--tideway-trace'))
            }
        }
        Drive { Invoke-TidewayCheck 'timing' 'tideway_proof' ($pilot + '--tideway-drive') }
        Stills { Invoke-TidewayCheck 'stills' 'tideway_review' ($pilot + '--quay-stills') }
        Photos { Invoke-TidewayCheck 'photos' 'tideway_proof' ($pilot + @('--tideway-drive','--drive-photos')) }
    }
} finally {
    $env:APPDATA,$env:LOCALAPPDATA,$env:TIDEWAY_OUT = $original
}
