@echo off
rem Ouvre le projet dans l'éditeur Godot
start "" "%~dp0tools\godot\Godot_v4.7.2-stable_win64.exe" --editor --path "%~dp0godot"
