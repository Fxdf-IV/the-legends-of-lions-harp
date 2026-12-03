@echo off
rem Importa o projeto e roda o teste de fumaca 2D sem janela. Log em output\smoke_2d.log
setlocal
set GODOT=C:\Program Files\Godot_v4.6.1.exe
cd /d "%~dp0.."
if not exist output mkdir output
echo Importando assets... > output\smoke_2d.log
"%GODOT%" --headless --path lion-harp-game --import --log-file "%CD%\output\import.log" >> output\smoke_2d.log 2>&1
echo === SMOKE === >> output\smoke_2d.log
"%GODOT%" --headless --path lion-harp-game --fixed-fps 60 --log-file "%CD%\output\smoke_run.log" res://scenes/tests/smoke_2d.tscn -- --qa-save >> output\smoke_2d.log 2>&1
echo EXIT %ERRORLEVEL% >> output\smoke_2d.log
echo Concluido. Pode fechar esta janela.
