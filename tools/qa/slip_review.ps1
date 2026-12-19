# Windows native QA. Run from a fully imported worktree on the matching revision.
param(
    [ValidateSet("views","bridge","timing","film")][string]$Case="views",
    [ValidatePattern("^[a-zA-Z0-9_-]+$")][string]$Run="local",
    [string]$Godot="$env:USERPROFILE\AppData\Local\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
)
$ErrorActionPreference = "Stop"
Push-Location (Join-Path $PSScriptRoot "..\..")
$previous = @($env:APPDATA,$env:LOCALAPPDATA,$env:SLIP_OUTPUT)
try {
    $base = Join-Path $PWD "qa-output\north-slip"
    if ((Get-PSDrive $PWD.Drive.Name).Free -lt 4GB) { throw "Insufficient recording space" }
    $env:APPDATA = "$base\Native\Roaming"
    $env:LOCALAPPDATA = "$base\Native\Local"
    $env:SLIP_OUTPUT = Join-Path $base $Run
    New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA,$env:SLIP_OUTPUT | Out-Null
    New-Item -ItemType File -Force -Path "$base\.gdignore" | Out-Null
    $flags = @("--path", ".", "--rendering-method", "forward_plus", "--rendering-driver", "vulkan",
        "--borderless", "--position", "0,0", "--resolution", "1920x1080", "--disable-vsync",
        "--audio-driver", "Dummy", "--script", "res://tests/slip_views.gd", "--quit-after", "30000")
    if ($Case -ne "timing") { $flags += @("--fixed-fps", "60") }
    $flags += @("--", "--skip-studio-intro")
    $marker = "SLIP VIEWS PASS"
    switch ($Case) {
        "bridge" { $flags += "--cascadia-assembly"; $marker = "09-bridge eye=" }
        "timing" { $flags += "--timing"; $marker = "lap 1 " }
        "film" { $flags += "--film"; $marker = "SLIP VIEWS PASS 900" }
    }
    $log = Join-Path $env:SLIP_OUTPUT "$Case.log"
    & $Godot @flags *> $log
    if ($LASTEXITCODE -or (Select-String -Path $log -Pattern "^(SCRIPT ERROR|SHADER ERROR|ERROR):") -or
        !(Select-String -Path $log -SimpleMatch $marker)) { throw "See $log" }
    Get-Content $log -Tail 5
} finally {
    $env:APPDATA,$env:LOCALAPPDATA,$env:SLIP_OUTPUT = $previous
    Pop-Location
}
