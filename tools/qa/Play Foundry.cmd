@echo off
setlocal
pushd "%~dp0..\.." || exit /b 1
set "GODOT_HOME=%LOCALAPPDATA%\Programs\Godot\4.8-stable"
if not exist "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" set "GODOT_HOME=%USERPROFILE%\AppData\Local\Programs\Godot\4.8-stable"
if not exist "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" (
 echo Requires Godot 4.8 stable in LocalAppData\Programs\Godot\4.8-stable
 exit /b 1
)
set "PROFILE_ROOT=%CD%\qa-output\foundry-skate\Play"
if /i "%~1"=="verify" set "PROFILE_ROOT=%CD%\qa-output\foundry-skate\Replay"
if /i "%~1"=="practice" set "PROFILE_ROOT=%CD%\qa-output\foundry-skate\Practice"
set "APPDATA=%PROFILE_ROOT%\Roaming"
set "LOCALAPPDATA=%PROFILE_ROOT%\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%" || exit /b 1
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%" || exit /b 1
if /i "%~1"=="verify" goto verify
if /i "%~1"=="practice" (
 start "" "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" --path "%CD%" --script res://tools/qa/foundry_practice.gd
 popd
 exit /b 0
)
start "" "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" --path "%CD%"
popd
exit /b 0
:verify
set "ENGINE=%GODOT_HOME%\Godot_v4.8-stable_win64_console.exe"
"%ENGINE%" --headless --path "%CD%" --fixed-fps 60 --quit-after 5000 --script res://tests/foundry_skate_smoke.gd > "%PROFILE_ROOT%\campaign.log" 2>&1
if errorlevel 1 exit /b 1
findstr /C:"ERROR:" "%PROFILE_ROOT%\campaign.log" && exit /b 1
findstr /C:"FOUNDRY CAMPAIGN PASS" "%PROFILE_ROOT%\campaign.log" || exit /b 1
"%ENGINE%" --headless --path "%CD%" --fixed-fps 60 --quit-after 5000 --script res://tests/foundry_skate_smoke.gd -- --reload > "%PROFILE_ROOT%\restore.log" 2>&1
if errorlevel 1 exit /b 1
findstr /C:"ERROR:" "%PROFILE_ROOT%\restore.log" && exit /b 1
findstr /C:"FOUNDRY RESTORE PASS" "%PROFILE_ROOT%\restore.log" || exit /b 1
"%ENGINE%" --headless --path "%CD%" --fixed-fps 60 --quit-after 5000 --script res://tests/foundry_lines_smoke.gd > "%PROFILE_ROOT%\lines.log" 2>&1
if errorlevel 1 exit /b 1
findstr /C:"ERROR:" "%PROFILE_ROOT%\lines.log" && exit /b 1
findstr /C:"FOUNDRY LINES PASS" "%PROFILE_ROOT%\lines.log" || exit /b 1
popd
exit /b 0
