@echo off
setlocal
set "ROOT=%~dp0"
where python >nul 2>nul
if not errorlevel 1 goto runpython
where py >nul 2>nul
if not errorlevel 1 goto runpy
echo ERROR: Python 3 was not found on PATH. Install Python 3 and retry.
exit /b 1

:runpython
python "%ROOT%code\run_noaf_all.py" %*
exit /b %errorlevel%

:runpy
py -3 "%ROOT%code\run_noaf_all.py" %*
exit /b %errorlevel%