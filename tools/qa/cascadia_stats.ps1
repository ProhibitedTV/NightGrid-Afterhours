param([string]$File = 'qa-output/cascadia/release/frames.csv')
# Nearest rank, with no trimming or synthetic samples. _process wall intervals
# exclude initial loading, first callback, screenshot capture and save work.
$ErrorActionPreference='Stop'
$rows = Import-Csv -LiteralPath $File
if ($rows.Count -lt 1) {throw "Missing timing samples"}
$clock = 0.0
foreach ($frame in $rows) {
    $clock += [double]$frame.wall_ms
    $frame | Add-Member -NotePropertyName elapsed -NotePropertyValue ([Math]::Round($clock/1000,3))
}
function Measure-Frames($set, $column) {
    [double[]]$values = @($set | ForEach-Object { [double]$_.$column })
    [Array]::Sort($values)
    $n = $values.Length
    if (!$n) {return}
    [ordered]@{
        samples = $n
        p50 = $values[[Math]::Ceiling(.50*$n)-1]
        p95 = $values[[Math]::Ceiling(.95*$n)-1]
        p99 = $values[[Math]::Ceiling(.99*$n)-1]
        max = $values[-1]
        gt16_67 = @($values.Where({$_ -gt 16.67})).Count
        gt33_3 = @($values.Where({$_ -gt 33.3})).Count
        gt50 = @($values.Where({$_ -gt 50})).Count
        gt100 = @($values.Where({$_ -gt 100})).Count
    }
}
[ordered]@{
    milliseconds=$clock
    wall_ms=Measure-Frames $rows 'wall_ms'
    engine_ms=Measure-Frames $rows 'engine_ms'
    departure_wall_ms=Measure-Frames ($rows.Where({[double]$_.x -lt 500})) 'wall_ms'
    span_wall_ms=Measure-Frames ($rows.Where({[double]$_.x -ge 500 -and [double]$_.x -lt 3150})) 'wall_ms'
    port_wall_ms=Measure-Frames ($rows.Where({[double]$_.x -ge 3150})) 'wall_ms'
    worst=($rows | Sort-Object {[double]$_.wall_ms} -Descending | Select-Object -First 8)
} | ConvertTo-Json -Depth 4
