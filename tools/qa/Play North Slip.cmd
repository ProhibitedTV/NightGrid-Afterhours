@echo off
setlocal
pushd "%~dp0..\.." || exit /b 1
set "GODOT_HOME=%LOCALAPPDATA%\Programs\Godot\4.8-stable"
if not exist "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" set "GODOT_HOME=%USERPROFILE%\AppData\Local\Programs\Godot\4.8-stable"
if not exist "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" (
 echo Requires Godot 4.8 stable in LocalAppData\Programs\Godot\4.8-stable
 exit /b 1
)
set "PROFILE_ROOT=%CD%\qa-output\north-slip\Play"
if /i "%~1"=="verify" set "PROFILE_ROOT=%CD%\qa-output\north-slip\Replay"
set "APPDATA=%PROFILE_ROOT%\Roaming"
set "LOCALAPPDATA=%PROFILE_ROOT%\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%" || exit /b 1
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%" || exit /b 1
if /i "%~1"=="verify" goto verify
start "" "%GODOT_HOME%\Godot_v4.8-stable_win64.exe" --path "%CD%"
popd
exit /b 0
:verify
set "ENGINE=%GODOT_HOME%\Godot_v4.8-stable_win64_console.exe"
call :run field FIELD --wave-field || exit /b 1
call :run surf SURF || exit /b 1
call :run barriers BOUNDARIES --barriers || exit /b 1
call :run fleet FLEET --water-fleet || exit /b 1
call :run restore RESTORE --reload || exit /b 1
popd
exit /b 0
:run
"%ENGINE%" --headless --path "%CD%" --fixed-fps 60 --quit-after 7000 --script res://tests/north_slip_smoke.gd -- %3 > "%PROFILE_ROOT%\%1.log" 2>&1
if errorlevel 1 exit /b 1
findstr /C:"ERROR:" "%PROFILE_ROOT%\%1.log" && exit /b 1
findstr /C:"NORTH SLIP %2 PASS" "%PROFILE_ROOT%\%1.log" || exit /b 1
exit /b 0
