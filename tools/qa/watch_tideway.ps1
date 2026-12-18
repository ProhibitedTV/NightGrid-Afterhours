# PowerShell 7. Independent first/warm profiles for each side, prior code first.
# The optional sampler uses no handles to process memory and records no command lines.
[CmdletBinding()]
param(
    [string]$Godot = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe",
    [switch]$Quay,
    [switch]$OnlyBoth,
    [string]$OutputRoot = (Join-Path ([IO.Path]::GetTempPath()) 'nightgrid-tideway')
)
$ErrorActionPreference = 'Stop'
$run = Join-Path $OutputRoot ('Watch-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $run | Out-Null
$run = (Resolve-Path -LiteralPath $run).Path
$done = [Threading.CancellationTokenSource]::new()
$observer = Start-ThreadJob -ArgumentList $done -ScriptBlock {
    param($token)
    $prior = @{}
    while (-not $token.IsCancellationRequested) {
        $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        $next = @{}
        $cpu = foreach ($p in Get-Process) {
            if ($p.Id -eq 0) { continue }
            $seconds = $p.CPU
            if ($null -eq $seconds) { continue }
            $next[$p.Id] = $seconds
            $ms = 1000 * ($seconds - ($prior[$p.Id] ?? $seconds))
            if ($ms -gt 40 -or $p.ProcessName -match 'godot|halo|blender|unreal|ffmpeg|tag_test|reach') {
                [pscustomobject]@{utcMs=$now; process=$p.ProcessName; pid=$p.Id; cpuMs=[math]::Round($ms,2)
                    startUtcMs=if($p.ProcessName -like 'Godot*'){([DateTimeOffset]$p.StartTime).ToUnixTimeMilliseconds()}else{0}}
            }
        }
        $cpu
        $prior = $next
        [void]$token.Token.WaitHandle.WaitOne(1000)
    }
}
try {
    foreach ($reference in @($true,$false)) {
        $label = if ($reference) {'reference'} else {'candidate'}
        if ($OnlyBoth -and $reference) { continue }
        if ($Quay -or $OnlyBoth) {
            $label = if ($reference) {'cull'} else {'both'}
            & "$PSScriptRoot/run_tideway.ps1" -Godot $Godot -Mode Trace -Cull -Canopy:(!$reference) -OutputRoot (Join-Path $run $label)
        } else {
            & "$PSScriptRoot/run_tideway.ps1" -Godot $Godot -Mode Trace -Reference:$reference -OutputRoot (Join-Path $run $label)
        }
    }
} finally {
    $done.Cancel()
    Receive-Job -Job $observer -Wait -AutoRemoveJob | Select-Object utcMs,process,pid,cpuMs,startUtcMs |
        Export-Csv -LiteralPath (Join-Path $run 'processes.csv')
    $done.Dispose()
}
