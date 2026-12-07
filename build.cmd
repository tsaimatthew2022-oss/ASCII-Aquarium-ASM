@echo off
call "%~dp0build.bat" /build
exit /b %errorlevel%
