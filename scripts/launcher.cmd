@echo off
rem The launcher's window by double-click (scripts\launcher.ps1); options pass through, e.g. launcher.cmd -NoGui
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0launcher.ps1" %*
if errorlevel 1 pause
