@echo off
chcp 65001 >nul
title ITE / IBE Editor Manual Installer

setlocal EnableDelayedExpansion

set "DEFAULT_MC=%APPDATA%\.minecraft"
set "SCRIPT_DIR=%~dp0"
set "PACK_MODS=%SCRIPT_DIR%mods"

cls
echo ===============================================
echo ITE / IBE Editor - manual mod installer
echo ===============================================
echo.
echo This installer only copies the mod jar to the mods folder.
echo Install NeoForge 1.21.4 in your launcher manually.
echo.
echo Default Minecraft folder:
echo %DEFAULT_MC%
echo.
set /p "MC_DIR=Enter Minecraft folder path or press Enter for default: "

if "%MC_DIR%"=="" set "MC_DIR=%DEFAULT_MC%"
set "MC_DIR=%MC_DIR:"=%"
set "TARGET_MODS=%MC_DIR%\mods"

if not exist "%PACK_MODS%" (
    echo.
    echo ERROR: local mods folder not found:
    echo %PACK_MODS%
    pause
    exit /b 1
)

set "FOUND_JAR="
for %%f in ("%PACK_MODS%\*.jar") do (
    set "FOUND_JAR=%%~ff"
    goto :found
)

echo.
echo ERROR: mod jar not found in:
echo %PACK_MODS%
echo.
echo Put your mod jar into the mods folder next to this installer.
pause
exit /b 1

:found
if not exist "%MC_DIR%" mkdir "%MC_DIR%"
if not exist "%TARGET_MODS%" mkdir "%TARGET_MODS%"

echo.
echo Found mod:
echo !FOUND_JAR!
echo.
echo Copying to:
echo %TARGET_MODS%
echo.

copy /Y "!FOUND_JAR!" "%TARGET_MODS%\" >nul
if errorlevel 1 (
    echo ERROR: failed to copy mod jar.
    pause
    exit /b 1
)

echo Done.
echo.
echo Next steps:
echo 1. Open your launcher.
echo 2. Select/install NeoForge 1.21.4.
echo 3. Press Play.
echo.
pause
