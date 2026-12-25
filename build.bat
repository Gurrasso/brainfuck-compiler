@echo off

rmdir /s /q bin
md bin


if "%1"=="release" (
    odin build src -out:bin\bfc.exe -o:speed -no-bounds-check
) else (
    odin build src -out:bin\bfc.exe -debug
)
