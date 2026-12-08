@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bin\launch-gpu-pack.ps1" %*
pause
