@echo off

cd ./bin
7z a -tzip -r "./release/gitob-win64-%DATE:~-4%-%DATE:~4,2%-%DATE:~7,2%.zip" gitob.exe README.md
if errorlevel 1 goto erroroccurred

goto noerrors

:erroroccurred

echo ???????????????????
echo    Error compile
echo ???????????????????
pause
goto :EOF
:noerrors

echo #######################
echo    Compile completed
echo #######################
pause
