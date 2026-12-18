@echo off
setlocal
set "A=%*"
if "%~1"=="-3.10" set "A=%A:*-3.10 =%"
if "%~1"=="-3.10" if "%~2"=="" set "A=-V"
"%~dp0runtime\python.exe" %A%
exit /b %ERRORLEVEL%
