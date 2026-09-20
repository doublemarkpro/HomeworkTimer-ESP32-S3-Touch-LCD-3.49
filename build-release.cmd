@echo off
setlocal

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build-release.ps1" %*
set "RESULT=%ERRORLEVEL%"

if not "%RESULT%"=="0" (
    echo.
    echo Build failed. See the error above.
) else (
    echo.
    echo Build finished. The release package is in the dist folder.
)

pause
exit /b %RESULT%
