@echo off
setlocal enabledelayedexpansion
echo Convert to ICO
REM 1. Define the common icon sizes
set SIZES=16 24 32 48 64 128 256 512

REM 2. Loop through each size and export sharp PNGs using Inkscape
for %%S in (%SIZES%) do (
    echo Size %%S
    inkscape gitob.svg -w %%S -h %%S -o "icon_%%S.png"
)

REM 3. Bundle them into a single .ico file using ImageMagick
magick convert icon_*.png ..\gitob.ico

copy icon_128.png ..\gitob.png
rem del *.png