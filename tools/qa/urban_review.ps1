# Run against an imported archive with -Project builds/baseline or the current worktree.
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Run,
    [ValidateSet('views','timing','film')][string]$Mode='views',
    [ValidateSet('campaign','regional','all')][string]$Area='all',
    [string]$Project=(Join-Path $PSScriptRoot '../..'),
    [string]$Revision='',
    [switch]$ParcelOcclusion,
    [string]$Driver=(Join-Path $PSScriptRoot 'urban_review.gd'),
    [string]$Godot="$env:USERPROFILE\AppData\Local\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$projectPath=(Resolve-Path $Project).Path
if (!(Test-Path -LiteralPath "$projectPath\.godot\imported")) {throw 'Import the project first.'}
$driver=(Resolve-Path -LiteralPath $Driver).Path
$previous=@($env:APPDATA,$env:LOCALAPPDATA,$env:URBAN_OUTPUT)
$areas=if ($Area -eq 'all') {'campaign','regional'} else {$Area}
if (!$Revision -and (Test-Path -LiteralPath "$projectPath\.git")) {
    $Revision=git -C $projectPath rev-parse HEAD
}
if (!$Revision) {throw 'Supply -Revision for an archive without git metadata.'}
try {
    foreach ($selection in $areas) {
        $out=Join-Path $repo "qa-output\urban\$Run\$selection\$Mode"
        if (Test-Path -LiteralPath $out) {throw "Existing review at $out. Choose a fresh Run."}
        $env:URBAN_OUTPUT=$out
        $env:APPDATA="$out\roaming"
        $env:LOCALAPPDATA="$out\local"
        New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
        $options=@('--path',$projectPath,'--rendering-method','forward_plus','--rendering-driver','vulkan',
            '--borderless','--position','0,0','--resolution','1920x1080','--audio-driver','Dummy',
            '--disable-vsync','--script',$driver,'--quit-after','30000')
        if ($Mode -eq 'views') {$options+=@('--fixed-fps','60')}
        if ($Mode -eq 'film') {$options+=@('--fixed-fps','30')}
        $options+=@('--','--skip-studio-intro',"--urban-$Mode")
        if ($selection -eq 'regional') {$options+='--cascadia-assembly'}
        if ($ParcelOcclusion) {$options+='--opaque-parcel-occlusion'}
        $metadata=@{revision=$Revision; script_sha256=(Get-FileHash $driver).Hash; mode=$Mode; area=$selection}
        if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
            $metadata.gpu=nvidia-smi --query-gpu=name,driver_version,memory.used,utilization.gpu --format=csv
        }
        $metadata | ConvertTo-Json | Set-Content -LiteralPath "$out\source.json" -Encoding UTF8
        $log=Join-Path $out 'run.log'
        & $Godot @options *> $log
        if ($LASTEXITCODE -or (Select-String -LiteralPath $log -Pattern '^(SCRIPT ERROR|SHADER ERROR|ERROR):') -or
            !(Select-String -LiteralPath $log -SimpleMatch 'URBAN REVIEW CAPTURED')) {throw "See $log"}
        Get-Content -LiteralPath $log -Tail 6
    }
} finally {
    $env:APPDATA,$env:LOCALAPPDATA,$env:URBAN_OUTPUT=$previous
}
