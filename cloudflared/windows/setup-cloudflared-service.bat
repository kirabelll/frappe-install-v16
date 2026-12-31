@echo off
REM Wrapper to run the PowerShell script as Administrator
REM Right-click this file and choose "Run as Administrator"

powershell -ExecutionPolicy Bypass -File "%~dp0\setup-cloudflared-service.ps1"

pause