@echo off
echo === Building example applications ===

bin\bfc.exe tests\hello_world.bf build\hello_world --time || exit /b 1
bin\bfc.exe tests\hello_world.bf build\unoptimized --time -O0 || exit /b 1
bin\bfc.exe tests\addition.bf build\addition --time || exit /b 1
