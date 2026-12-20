@echo off
setlocal
title Fix Explorer + Group OneDrives

set "MYGUID={5C8D1E2A-7B3F-4A91-9E6D-2F1B0A7C4D53}"
set "GROUP=%USERPROFILE%\OneDrives"
set "INSTDIR=%LOCALAPPDATA%\OneDriveGroup"
set "NS=HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Desktop\NameSpace"
set "CLS=HKCU\Software\Classes\CLSID\%MYGUID%"
set "ADV=HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
set "CHANGED=0"

if /i "%~1"=="hide" goto silent

echo.
echo  1 = Apply (fix Explorer + one OneDrive arrow)
echo  2 = Undo (restore original OneDrive entries)
echo.
choice /c 12 /n /m "Choose 1 or 2: "
if errorlevel 2 goto undo

:apply
echo Linking both OneDrives into one folder...
if not exist "%GROUP%" mkdir "%GROUP%"
for /d %%D in ("%GROUP%\*") do rmdir "%%D" >nul 2>&1
for /f "tokens=2*" %%A in ('reg query "HKCU\Software\Microsoft\OneDrive\Accounts" /s /v UserFolder 2^>nul ^| findstr /c:"UserFolder"') do call :link "%%B"
call :link "%OneDriveConsumer%"
call :link "%OneDriveCommercial%"

echo Picking icon...
set "ICON=%SystemRoot%\system32\shell32.dll,4"
if exist "%ProgramFiles%\Microsoft OneDrive\OneDrive.exe" set "ICON=%ProgramFiles%\Microsoft OneDrive\OneDrive.exe,0"
if exist "%LOCALAPPDATA%\Microsoft\OneDrive\OneDrive.exe" set "ICON=%LOCALAPPDATA%\Microsoft\OneDrive\OneDrive.exe,0"

echo Adding single OneDrive node...
reg add "%CLS%" /ve /d "OneDrive" /f >nul
reg add "%CLS%" /v "System.IsPinnedToNameSpaceTree" /t REG_DWORD /d 1 /f >nul
reg add "%CLS%" /v "SortOrderIndex" /t REG_DWORD /d 66 /f >nul
reg add "%CLS%\DefaultIcon" /ve /d "%ICON%" /f >nul
reg add "%CLS%\InProcServer32" /ve /d "%SystemRoot%\system32\shell32.dll" /f >nul
reg add "%CLS%\InProcServer32" /v "ThreadingModel" /d "Both" /f >nul
reg add "%CLS%\Instance" /v "CLSID" /d "{0E5AAE11-A475-4c5b-AB00-C66DE400274E}" /f >nul
reg add "%CLS%\Instance\InitPropertyBag" /v "Attributes" /t REG_DWORD /d 17 /f >nul
reg add "%CLS%\Instance\InitPropertyBag" /v "TargetFolderPath" /d "%GROUP%" /f >nul
reg add "%CLS%\ShellFolder" /v "FolderValueFlags" /t REG_DWORD /d 40 /f >nul
reg add "%CLS%\ShellFolder" /v "Attributes" /t REG_DWORD /d 4034920525 /f >nul
reg add "%NS%\%MYGUID%" /ve /d "OneDrive" /f >nul
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel" /v "%MYGUID%" /t REG_DWORD /d 1 /f >nul

echo Hiding the original OneDrive entries...
for /f "delims=" %%K in ('reg query "%NS%" 2^>nul') do call :hideone "%%~nxK"

echo Keeping them hidden after every login (OneDrive re-adds them)...
if not exist "%INSTDIR%" mkdir "%INSTDIR%"
copy /y "%~f0" "%INSTDIR%\Fix_Explorer_OneDrive.bat" >nul
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "HideOneDriveEntries" /d "\"%INSTDIR%\Fix_Explorer_OneDrive.bat\" hide" /f >nul

echo Resetting navigation pane to default layout...
reg add "%ADV%" /v "NavPaneShowAllFolders" /t REG_DWORD /d 0 /f >nul
reg add "%ADV%" /v "NavPaneExpandToCurrentFolder" /t REG_DWORD /d 0 /f >nul
goto fixexplorer

:undo
echo Restoring original OneDrive entries...
for /f "delims=" %%K in ('reg query "%NS%" 2^>nul') do call :showone "%%~nxK"
reg delete "%NS%\%MYGUID%" /f >nul 2>&1
reg delete "%CLS%" /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel" /v "%MYGUID%" /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "HideOneDriveEntries" /f >nul 2>&1
for /d %%D in ("%GROUP%\*") do rmdir "%%D" >nul 2>&1
rmdir "%GROUP%" >nul 2>&1
reg add "%ADV%" /v "NavPaneShowAllFolders" /t REG_DWORD /d 0 /f >nul
reg add "%ADV%" /v "NavPaneExpandToCurrentFolder" /t REG_DWORD /d 0 /f >nul
goto fixexplorer

:silent
timeout /t 30 /nobreak >nul
for /f "delims=" %%K in ('reg query "%NS%" 2^>nul') do call :hideone "%%~nxK"
if "%CHANGED%"=="1" (
    taskkill /f /im explorer.exe >nul 2>&1
    start explorer.exe
)
exit /b

:fixexplorer
echo Fixing Explorer (clearing caches, restarting)...
taskkill /f /im explorer.exe >nul 2>&1
del /f /q "%LOCALAPPDATA%\IconCache.db" >nul 2>&1
del /f /q "%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache*" >nul 2>&1
del /f /q "%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache*" >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\Shell\BagMRU" /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\Shell\Bags" /f >nul 2>&1
start explorer.exe
echo.
echo Done.
timeout /t 3 >nul
exit /b

:link
if "%~1"=="" exit /b
if not exist "%~1\" exit /b
if exist "%GROUP%\%~nx1" exit /b
mklink /J "%GROUP%\%~nx1" "%~1" >nul
exit /b

:hideone
set "G=%~1"
if /i "%G%"=="%MYGUID%" exit /b
reg query "HKCR\CLSID\%G%" /ve 2>nul | find /i "OneDrive" >nul
if errorlevel 1 exit /b
reg query "HKCU\Software\Classes\CLSID\%G%" /v "System.IsPinnedToNameSpaceTree" 2>nul | find "0x0" >nul
if errorlevel 1 set "CHANGED=1"
reg add "HKCU\Software\Classes\CLSID\%G%" /v "System.IsPinnedToNameSpaceTree" /t REG_DWORD /d 0 /f >nul
exit /b

:showone
set "G=%~1"
if /i "%G%"=="%MYGUID%" exit /b
reg query "HKCR\CLSID\%G%" /ve 2>nul | find /i "OneDrive" >nul
if errorlevel 1 exit /b
reg add "HKCU\Software\Classes\CLSID\%G%" /v "System.IsPinnedToNameSpaceTree" /t REG_DWORD /d 1 /f >nul
exit /b
