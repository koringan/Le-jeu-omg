@echo off
setlocal
cd /d "%~dp0"
echo SISYPHUS - Diagnostic de demarrage Windows
echo Le jeu va demarrer avec journalisation detaillee.
echo Si la fenetre reste grise, le journal sera conserve ici : %~dp0sisyphus.log
if exist "%~dp0sisyphus.log" del "%~dp0sisyphus.log"
"%~dp0Sisyphus.exe" --verbose --log-file "%~dp0sisyphus.log"
set GAME_EXIT=%ERRORLEVEL%
echo Jeu termine (code %GAME_EXIT%).
if exist "%~dp0sisyphus.log" (
  notepad "%~dp0sisyphus.log"
) else (
  echo Aucun journal cree : echec possible avant le demarrage de Godot.
)
echo Transmets le fichier sisyphus.log pour diagnostic.
pause
endlocal
