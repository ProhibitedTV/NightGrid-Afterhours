@echo off
setlocal
rem Keep this playtest's settings and saves beside its own Windows build.
set "APPDATA=%~dp0Profile\Roaming"
set "LOCALAPPDATA=%~dp0Profile\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "" /D "%~dp0" "%~dp0Cascadia.exe"
endlocal
