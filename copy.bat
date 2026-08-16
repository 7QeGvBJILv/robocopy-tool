@echo off
setlocal enabledelayedexpansion

echo ===================================================
echo     Robocopy Data Move / Copy Tool (Folder Loop)
echo ===================================================
echo.

:: 1. Source Directory Input
set /p "SRC=Enter Parent Source Folder Path: "
if defined SRC set "SRC=!SRC:"=!"

:: 2. Destination Directory Input
set /p "DST=Enter Parent Destination Folder Path: "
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
echo Capturing parent source folder's own timestamps/attributes...
:: (robocopy's /DCOPY:DAT never restores timestamps/attributes of the very
::  top-level folder it's pointed at - only of the subfolders underneath.
::  We capture everything up-front, since MOVE mode can delete folders
::  once they become empty.)
set "SRC_P_CTIME=" & set "SRC_P_WTIME=" & set "SRC_P_ATIME=" & set "SRC_P_ATTR="
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%SRC%').CreationTime.ToString('o')"`) do set "SRC_P_CTIME=%%A"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%SRC%').LastWriteTime.ToString('o')"`) do set "SRC_P_WTIME=%%A"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%SRC%').LastAccessTime.ToString('o')"`) do set "SRC_P_ATIME=%%A"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "[int](Get-Item -LiteralPath '%SRC%').Attributes"`) do set "SRC_P_ATTR=%%A"

echo Processing each subfolder one by one...
echo.

:: Loop through each subfolder in Source directory
for /d %%D in ("%SRC%\*") do (
    set "SUB_FOLDER=%%~nxD"
    echo ---------------------------------------------------
    echo Processing Subfolder: !SUB_FOLDER!
    echo ---------------------------------------------------

    :: Capture this subfolder's own timestamps/attributes before copying it
    set "SUB_CTIME=" & set "SUB_WTIME=" & set "SUB_ATIME=" & set "SUB_ATTR="
    for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%%D').CreationTime.ToString('o')"`) do set "SUB_CTIME=%%A"
    for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%%D').LastWriteTime.ToString('o')"`) do set "SUB_WTIME=%%A"
    for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Item -LiteralPath '%%D').LastAccessTime.ToString('o')"`) do set "SUB_ATIME=%%A"
    for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "[int](Get-Item -LiteralPath '%%D').Attributes"`) do set "SUB_ATTR=%%A"

    robocopy "%%D" "%DST%\!SUB_FOLDER!" /E /COPYALL /DCOPY:DAT %MODE_OPT% /R:1 /W:1 /NDL /TEE /LOG+:"%LOG_FILE%"

    :: Restore this subfolder's own timestamps/attributes on the destination
    if exist "%DST%\!SUB_FOLDER!\" (
        if defined SUB_CTIME (
            powershell -NoProfile -Command "$d = Get-Item -LiteralPath '%DST%\!SUB_FOLDER!'; $d.CreationTime = [datetime]'!SUB_CTIME!'; $d.LastWriteTime = [datetime]'!SUB_WTIME!'; $d.LastAccessTime = [datetime]'!SUB_ATIME!'; $d.Attributes = [System.IO.FileAttributes]!SUB_ATTR!"
        ) else (
            echo [WARN] Could not read attributes for !SUB_FOLDER!, skipped restore.
        )
    )
    echo.
)

:: Process remaining files in the root source directory (if any)
echo ---------------------------------------------------
echo Processing Root Files in Source Folder...
echo ---------------------------------------------------
robocopy "%SRC%" "%DST%" /LEV:1 /COPYALL /DCOPY:DAT %MODE_OPT% /R:1 /W:1 /NDL /TEE /LOG+:"%LOG_FILE%"

:: Restore the parent source folder's own timestamps/attributes on the destination
echo ---------------------------------------------------
echo Restoring Parent Folder's own Attributes ^& Timestamps...
echo ---------------------------------------------------
if exist "%DST%\" (
    if defined SRC_P_CTIME (
        powershell -NoProfile -Command "$d = Get-Item -LiteralPath '%DST%'; $d.CreationTime = [datetime]'%SRC_P_CTIME%'; $d.LastWriteTime = [datetime]'%SRC_P_WTIME%'; $d.LastAccessTime = [datetime]'%SRC_P_ATIME%'; $d.Attributes = [System.IO.FileAttributes]%SRC_P_ATTR%"
    ) else (
        echo [WARN] Could not read parent folder attributes, skipped restore.
    )
)

:: If MOVE mode was selected, remove the empty parent source directory if empty
if "%MODE_CHOICE%"=="1" (
    rd "%SRC%" > nul 2>&1
)

echo.
echo ===================================================
echo All folders processed successfully!
echo Log File: %LOG_FILE%
echo ===================================================
echo.
pause
