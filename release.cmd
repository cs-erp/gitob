@echo off
if exist gitob.exe (del gitob.exe)

lazbuild --build-mode=Release gitob.lpr -r -B
if errorlevel 1 goto erroroccurred

upx gitob.exe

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
