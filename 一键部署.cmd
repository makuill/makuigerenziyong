@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
title 学习通刷课 - 一键部署
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0deploy.ps1"
if errorlevel 1 (
  echo.
  echo [ERROR] 部署脚本执行失败，请查看上面的提示。
  pause
)
endlocal
