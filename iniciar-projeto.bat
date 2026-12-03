@echo off
title SafeRoute - Executando na Porta 3003
cd /d "%~dp0"
echo ====================================================
echo   Iniciando SafeRoute na Porta 3003
echo ====================================================
echo.
echo Abrindo navegador em http://localhost:3003 ...
start "" "http://localhost:3003"
echo.
node backend/server.js
pause
