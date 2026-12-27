# Use a Windows playtest bundle or a local export with adjacent revision.txt.
param(
    [Parameter(Mandatory)][string]$Package,
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Run,
    [ValidateSet('drive','night','sites','busy','film','port','fast')][string]$Route='drive',
    [ValidateSet('default','safe','separate')][string]$Thread='default',
    [switch]$Trace,
    [switch]$GpuProfile,
    [switch]$Counters
)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$folder=(Resolve-Path $Package).Path
$exe=Join-Path $folder 'NightGrid-Afterhours.exe'
$pack=Join-Path $folder 'NightGrid-Afterhours.pck'
$dest=Join-Path $repo "qa-output/urban/pipe-$Run"
if ((Test-Path $dest) -or !(Test-Path $pack)){throw 'Choose a fresh run and an existing exported build'}
$original=@($env:APPDATA,$env:LOCALAPPDATA,$env:URBAN_OUTPUT)
try {
    $env:URBAN_OUTPUT=$dest
    $env:APPDATA=Join-Path $dest 'roaming'
    $env:LOCALAPPDATA=Join-Path $dest 'local'
    New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $argsList=@('--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution','1920x1080',
        '--position','0,0','--borderless','--disable-vsync','--audio-driver','Dummy','--log-file',('"'+$dest+'\run.log"'))
    if ($Thread -ne 'default'){$argsList+=@('--render-thread',$Thread)}
    if ($GpuProfile){$argsList+='--gpu-profile'}
    if ($Route -eq 'film'){$argsList+=@('--fixed-fps','30')}
    $argsList+=@('--','--skip-studio-intro','--verify-urban')
    if ($Route -eq 'film'){$argsList+='--urban-film'}else{$argsList+='--urban-timing'}
    if ($Route -in 'fast','port'){$argsList+='--cascadia-assembly'}
    if ($Route -in 'sites','port','busy'){$argsList+='--urban-sites'}
    if ($Route -eq 'busy'){$argsList+='--urban-busy'}
    if ($Route -eq 'fast'){$argsList+='--urban-fast'}
    if ($Route -eq 'night'){$argsList+='--urban-night'}
    if ($Trace){$argsList+='--trace-pipeline'}
    if (Test-Path -LiteralPath "$folder/BUILD-INFO.txt") {
        $identity=Select-String -LiteralPath "$folder/BUILD-INFO.txt" -Pattern '^Source commit: ([0-9a-f]{40})$'
        if (@($identity).Count -ne 1) {throw 'Invalid Windows package identity'}
        $revision=$identity.Matches[0].Groups[1].Value
    } else {
        $revision=Get-Content "$folder/revision.txt" -First 1
    }
    $meta=@{revision=$revision;pack=(Get-FileHash $pack).Hash
        route=$Route;thread=$Thread;trace=[bool]$Trace;gpu_profile=[bool]$GpuProfile;counters=[bool]$Counters}
    $meta | ConvertTo-Json | Set-Content "$dest/source.json" -Encoding UTF8
    $p=Start-Process -FilePath $exe -WorkingDirectory $folder -WindowStyle Hidden -ArgumentList $argsList -PassThru
    $samples=[Collections.Generic.List[string]]::new()
    $samples.Add('unix_ms,working_bytes,private_bytes,cpu_ms')
    $deadline=(Get-Date).AddSeconds(210)
    if ($Counters) {
        $probe=Start-Process -FilePath (Get-Command nvidia-smi.exe).Source -WindowStyle Hidden -PassThru -RedirectStandardOutput "$dest/nvidia.csv" -ArgumentList @('--query-gpu=timestamp,name,pstate,clocks.gr,clocks.mem,utilization.gpu,utilization.memory,memory.used,power.draw','--format=csv,nounits','-lms','500')
        Start-Sleep -Seconds 5
        $counter=Start-Process -FilePath (Get-Command typeperf.exe).Source -WindowStyle Hidden -PassThru -ArgumentList @(
            ('"\GPU Engine(pid_'+$p.Id+'_*)\Utilization Percentage"'),('"\GPU Process Memory(pid_'+$p.Id+'_*)\Dedicated Usage"'),
            ('"\GPU Process Memory(pid_'+$p.Id+'_*)\Shared Usage"'),'-si','1','-sc','150','-o',('"'+$dest+'\engines.csv"'))
    }
    while (!$p.WaitForExit(500)) {
        if ((Get-Date) -gt $deadline){throw "Inspect process $($p.Id) for timeout"}
        $p.Refresh()
        if ($p.HasExited){break}
        $now=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        $samples.Add("$now,$($p.WorkingSet64),$($p.PrivateMemorySize64),$([int64]$p.TotalProcessorTime.TotalMilliseconds)")
        if ($Counters) {
            $p.Threads | ForEach-Object {try {"$now,$($_.Id),$([int64]$_.TotalProcessorTime.TotalMilliseconds)"} catch [System.ComponentModel.Win32Exception] {}} | Add-Content "$dest/threads.csv"
        }
    }
    $samples | Set-Content "$dest/process.csv" -Encoding ascii
    if ($p.ExitCode -or !(Test-Path "$dest/review.json") -or (Select-String -LiteralPath "$dest/run.log" -Pattern '^(SCRIPT ERROR|SHADER ERROR|ERROR):')){throw "Inspect $dest/run.log"}
    $events = Get-ChildItem -LiteralPath "$dest/roaming" -Filter '*.jsonl' -File -Recurse
    if ($events | Select-String -Pattern '"event"\s*:\s*"respawn"') {
        throw "Invalid route, actor respawned in $dest"
    }
    Get-Content "$dest/run.log" -Tail 2
} finally {
    foreach ($task in @($probe,$counter)) {
        if ($task -and !$task.HasExited){$task.Kill(); $task.WaitForExit()}
    }
    $env:APPDATA,$env:LOCALAPPDATA,$env:URBAN_OUTPUT=$original
}
