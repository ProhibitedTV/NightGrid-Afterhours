# Invoke from a complete import. Use a fresh Run for each uncapped drive.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Run,
    [Parameter(Mandatory)][ValidateSet("audit","probe","views","drive","restore","return","film")][string[]]$Cases,
    [string]$Godot="$env:USERPROFILE\AppData\Local\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
)
$ErrorActionPreference="Stop"
$qa=Join-Path $PSScriptRoot "..\..\qa-output\cascadia"
$qa=[IO.Path]::GetFullPath($qa)
$g=$Godot
$keys="APPDATA","LOCALAPPDATA","CASCADIA_QA","CASCADIA_MODE","CASCADIA_OUT","LAND_PASS"
$previous=@{}
foreach($key in $keys){$previous[$key]=[Environment]::GetEnvironmentVariable($key)}
Push-Location (Join-Path $PSScriptRoot "..\..")
try {
 New-Item -ItemType Directory -Path $qa -Force | Out-Null
 New-Item -ItemType File -Path "$qa\.gdignore" -Force | Out-Null
foreach ($case in $Cases) {
 if((Get-PSDrive C).Free -lt $(if($case -eq 'film'){4GB}else{2400MB})){throw 'space'}
 $out="$qa\$Run"
 if ($case -in @('film','drive') -and (Test-Path "$out\$case\Roaming")){throw "Use an unused run for a fresh start"}
 $env:CASCADIA_OUT=$out
 $env:LAND_PASS=$case
 $env:CASCADIA_MODE=if($case -in @('drive','film')){'time'}else{$case}
 $env:CASCADIA_QA=if($case -in @('views','probe','return')){'off'}else{'isolated'}
 $profile=if($case -in @('restore','return')){'drive'}else{$case}
 $env:APPDATA="$out\$profile\Roaming"
 $env:LOCALAPPDATA="$out\$profile\Local"
 New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA -Force | Out-Null
 $flags=@('--path','.', '--audio-driver','Dummy','--quit-after','39000')
 if($case -in @('audit','restore','return')){$flags+='--headless'}else{$flags+=@('--rendering-method','forward_plus','--rendering-driver','vulkan','--borderless','--position','0,0','--resolution','1920x1080','--disable-vsync')}
 if($case -ne 'drive'){$flags+=@('--fixed-fps', $(if($case -eq 'film'){'30'}else{'60'}))}
 if($case -notin @('audit','restore')){$flags+=@('--script','res://tools/qa/cascadia_landscape.gd')}
 $flags+=@('--','--skip-studio-intro','--cascadia-assembly')
 $log="$out\$case.log"
 $start=Get-Date
 $p=Start-Process -FilePath $g -ArgumentList $flags -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru
 $samples=[Collections.Generic.List[string]]::new()
 $samples.Add('elapsed_ms,resident_bytes,private_bytes')
 $child=$null
 while(!$p.HasExited) {
  if(!$child){$child=Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.Id) AND Name like 'Godot%'" | Select-Object -First 1 -ExpandProperty ProcessId}
  if($child){$proc=Get-Process -Id $child -ErrorAction SilentlyContinue; if ($proc){$samples.Add(('{0},{1},{2}' -f [int]((Get-Date)-$start).TotalMilliseconds,$proc.WorkingSet64,$proc.PrivateMemorySize64))}}
  Start-Sleep -Milliseconds 500
 }
 $samples | Set-Content "$out\$case-ram.csv" -Encoding utf8NoBOM
 Get-Content $log -Tail 5
 $failures=Select-String -Path "$log.err",$log -Pattern '^(SCRIPT ERROR|ERROR|SHADER ERROR)'
 $markers=@{views="LAND VIEWS PASS";drive="DRIVE SAVE PASS";restore="PORT EXIT AND REENTRY PASS";film="DRIVE SAVE PASS";audit="AUDIT pairs=42 directed=16 .*failures=0 ";probe="BED CHECK .*holes=0";"return"="RETURN PASS"}
 if($p.ExitCode -or $failures -or !(Select-String -Path $log -Pattern $markers[$case])){Get-Content "$log.err" -Tail 10;throw $case}
}
} finally {
 Pop-Location
 foreach($key in $keys){[Environment]::SetEnvironmentVariable($key,$previous[$key])}
}
