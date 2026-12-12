@echo off
title Servidor Rojo - Survive Your ANIME Ideas
cd /d "%~dp0"
echo Encerrando qualquer servidor Rojo anterior que esteja ocupando a porta...
taskkill /F /IM rojo.exe >nul 2>&1
timeout /t 1 /nobreak >nul
cls
echo ============================================================
echo    SERVIDOR ROJO - SURVIVE YOUR ANIME IDEAS (ROBLOX)
echo ============================================================
echo.
echo Pasta ativa: %~dp0
echo Deixe esta janela ABERTA enquanto estiver no Roblox Studio!
echo.
echo Para desconectar ou fechar o servidor mais tarde, basta fechar esta janela.
echo ============================================================
echo.
rojo.exe serve
pause
