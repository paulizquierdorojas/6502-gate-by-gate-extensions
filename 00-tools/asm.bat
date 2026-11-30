@echo off
setlocal
rem ==============================================================================
rem BATCH SCRIPT TO ASSEMBLE AND LINKING 6502 ASSEMBLY SOURCE CODE WITH CA65
rem ==============================================================================

:: Check minimum parameter count
if "%~2"=="" goto :usage

:: Check file extensions (.s and .cfg, case-insensitive)
if /I not "%~x1"==".s" (
    echo Error: First argument must be a .s assembly file.
    goto :usage
)
if /I not "%~x2"==".cfg" (
    echo Error: Second argument must be a .cfg linker configuration file.
    goto :usage
)

:: Check if input files exist
if not exist "%~1" (
    echo Error: Assembly file "%~1" not found.
    exit /b 1
)
if not exist "%~2" (
    echo Error: Config file "%~2" not found.
    exit /b 1
)

:: Save first two arguments and collect optional extra ca65 flags (%3, %4, ...)
set "SRC_FILE=%~1"
set "CFG_FILE=%~2"
set "BASE_NAME=%~n1"
set "CA65_OPTS="

shift
shift
:collect_opts
if "%~1"=="" goto :opts_done
set "CA65_OPTS=%CA65_OPTS% %1"
shift
goto :collect_opts
:opts_done

:: Create build directory if it does not exist
if not exist "build" mkdir "build"

:: Assemble with ca65
echo Assembling "%SRC_FILE%"...
ca65 %CA65_OPTS% -l "build\%BASE_NAME%.lst" -o "build\%BASE_NAME%.o" "%SRC_FILE%"
if errorlevel 1 (
    echo Error: ca65 assembly failed.
    exit /b %errorlevel%
)

:: Link with ld65
echo Linking "%BASE_NAME%.bin" using "%CFG_FILE%"...
ld65 -C "%CFG_FILE%" -o "%BASE_NAME%.bin" "build\%BASE_NAME%.o"
if errorlevel 1 (
    echo Error: ld65 linking failed.
    exit /b %errorlevel%
)

echo Success: "%BASE_NAME%.bin" created.
exit /b 0

:usage
echo.
echo Usage: %~nx0 ^<source.s^> ^<linker.cfg^> [ca65 options...]
echo Example: %~nx0 basic.s basic.cfg -I msbasic
exit /b 1
