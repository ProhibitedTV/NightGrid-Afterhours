@echo off
setlocal
rem Use the regular campaign and keep this playtest's saves beside the EXE.
set "APPDATA=%~dp0Profile\Roaming"
set "LOCALAPPDATA=%~dp0Profile\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "" /D "%~dp0" "%~dp0NightGrid-Afterhours.exe"
endlocal
