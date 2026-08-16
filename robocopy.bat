@echo off
setlocal enabledelayedexpansion

echo ===================================================
echo     Robocopy Data Move / Copy Tool
REM      robocopy "D:\02_videos\MIJIA_RECORD_VIDEO\20260814copy" "F:\02_Videos\MIJIA_RECORD_VIDEO\20260814copy" /E /COPYALL /DCOPY:DAT /MOVE
echo ===================================================
echo.

:: 1. Source Directory Input
set /p "SRC=Enter Source Folder Path: "
if defined SRC set "SRC=!SRC:"=!"

:: 2. Destination Directory Input
set /p "DST=Enter Destination Folder Path: "
if defined DST set "DST=!DST:"=!"

if not exist "%SRC%\" (
    echo.
    echo [ERROR] Source folder not found: %SRC%
    echo.
    pause
    exit /b 1
)

echo.
echo ---------------------------------------------------
echo Select Mode:
echo   [1] MOVE (Delete source files)
echo   [2] COPY (Keep source files)
echo ---------------------------------------------------
set /p "MODE_CHOICE=Select (1 or 2): "

set "MODE_OPT="
set "MODE_NAME=COPY"
if "%MODE_CHOICE%"=="1" (
    set "MODE_OPT=/MOVE"
    set "MODE_NAME=MOVE"
)

:: Log File Setup
set "YYYY=%DATE:~0,4%"
set "MM=%DATE:~5,2%"
set "DD=%DATE:~8,2%"
set "TIME_STR=%TIME: =0%"
set "HH=%TIME_STR:~0,2%"
set "MIN=%TIME_STR:~3,2%"
set "SEC=%TIME_STR:~6,2%"

set "LOG_FILE=%~dp0robocopy_%YYYY%%MM%%DD%_%HH%%MIN%%SEC%.log"

echo.
echo ===================================================
echo Check Settings:
echo   Mode    : %MODE_NAME%
echo   Source  : %SRC%
echo   Dest    : %DST%
echo   LogFile : %LOG_FILE%
echo ===================================================
echo.
pause

echo.
echo Capturing original folder's own timestamps/attributes...
:: (robocopy's /DCOPY:DAT only fixes timestamps/attributes of SUBfolders,
::  never the top-level SRC/DST folder itself, so we save & restore it manually.
::  This MUST happen before robocopy runs, because in MOVE mode the source
::  folder itself can be deleted once it becomes empty.)
set "SRC_CTIME=" & set "SRC_WTIME=" & set "SRC_ATIME=" & set "SRC_ATTR="
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%SRC%').CreationTime.ToString('o')"`) do set "SRC_CTIME=%%A"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%SRC%').LastWriteTime.ToString('o')"`) do set "SRC_WTIME=%%A"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%SRC%').LastAccessTime.ToString('o')"`) do set "SRC_ATIME=%%A"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "[int](Get-Item -LiteralPath '%SRC%').Attributes"`) do set "SRC_ATTR=%%A"

echo Processing...
echo.

:: Robocopy Execution
robocopy "%SRC%" "%DST%" /E /COPYALL /DCOPY:DAT %MODE_OPT% /R:1 /W:1 /NDL /TEE /LOG+:"%LOG_FILE%"

echo.
echo Restoring original folder's own timestamps/attributes on destination...
if exist "%DST%\" (
    if defined SRC_CTIME (
        powershell -NoProfile -Command "$d = Get-Item -LiteralPath '%DST%'; $d.CreationTime = [datetime]'%SRC_CTIME%'; $d.LastWriteTime = [datetime]'%SRC_WTIME%'; $d.LastAccessTime = [datetime]'%SRC_ATIME%'; $d.Attributes = [System.IO.FileAttributes]%SRC_ATTR%"
    ) else (
        echo [WARN] Could not read original attributes, skipped restore.
    )
) else (
    echo [WARN] Destination folder not found, skipped attribute restore.
)

echo.
echo ===================================================
echo Complete!
echo Log File: %LOG_FILE%
echo ===================================================
echo.
pause
