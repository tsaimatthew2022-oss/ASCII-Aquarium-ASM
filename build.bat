@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not defined IRVINE_HOME set "IRVINE_HOME=.."
if not exist "%IRVINE_HOME%\Irvine32.inc" goto missing
if not exist build mkdir build
if not exist build goto failed
set "assembler=%IRVINE_HOME%\ML.EXE"
set "linker=%IRVINE_HOME%\link.exe"
set "vswhere=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%vswhere%" (
    for /f "usebackq delims=" %%L in (`"%vswhere%" -latest -products * -find VC\Tools\MSVC\**\bin\Hostx64\x86\link.exe`) do (
        set "linker=%%L"
        if not exist "%assembler%" set "assembler=%%~dpLml.exe"
    )
)
for %%M in (main render fish_ai fishing win_physics) do (
    "%assembler%" /nologo /c /coff /Iinclude /I"%IRVINE_HOME%" /Fobuild\%%M.obj src\%%M.asm
    if errorlevel 1 goto failed
)
"%linker%" /nologo /subsystem:console /out:Aquarium.exe build\main.obj build\render.obj build\fish_ai.obj build\fishing.obj build\win_physics.obj "%IRVINE_HOME%\Irvine32.lib" "%IRVINE_HOME%\Kernel32.Lib" "%IRVINE_HOME%\User32.Lib"
if errorlevel 1 goto failed
copy /y Aquarium.exe AsciiQuarium.exe >nul
if errorlevel 1 goto failed
echo Built Aquarium.exe
if /i "%~1"=="/build" goto done
Aquarium.exe
if errorlevel 1 goto failed
:done
popd
exit /b 0
:missing
echo Set IRVINE_HOME to the folder containing Irvine32.inc and the course libraries.
:failed
popd
exit /b 1
