@echo off
setlocal
cd /d "%~dp0" || exit /b 1
python "studio-hq\server.py"
if errorlevel 1 pause
