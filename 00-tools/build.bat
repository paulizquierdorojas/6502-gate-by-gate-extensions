@echo off
setlocal enabledelayedexpansion
rem ==============================================================================
rem GENERIC BUILD BATCH SCRIPT FOR VERILOG SYSTHESIS AND FLASHING THE BOARD
rem ==============================================================================

rem Configuration for the FPGA-Build
set "BUILD=build"
set "DEVICE=GW2AR-LV18QN88C8/I7"
set "FAMILY=GW2A-18C"
set "FREQ=27"

rem default values
set "MODE_FLAG="
set "TOP_MODULE=top"
set "NAME="
set "EXTRA_FILES="

rem Parameter validation
if "%~1" == "" goto :usage
if /i "%~1" == "clean" goto :clean

rem determine Mode
if /i "%~1" == "-test"  goto :parse_test_args
if /i "%~1" == "-view"  goto :parse_view_args
if /i "%~1" == "-top"   goto :parse_build_args
if /i "%~1" == "-flash" goto :parse_flash_args
if /i "%~1" == "-burn"  goto :parse_burn_args
goto :usage


rem ==============================================================================
rem ARGUMENT-PARSER
rem ==============================================================================

:parse_test_args
set "MODE_FLAG=test"
rem shifts to main verilog file
shift
for %%A in ("%~1") do set "NAME=%%~nA"

:loop_test_shift
shift
if "%~1" == "" goto :start_execution
for %%B in ("%~1") do set "ADD_NAME=%%~nB"
set "EXTRA_FILES=!EXTRA_FILES! "%ADD_NAME%.v""
goto :loop_test_shift


:parse_view_args
set "MODE_FLAG=view"
rem expecting "-top" as next Parameter
shift
if /i not "%~1" == "-top" goto :usage
rem shifts to the name of the top module
shift
set "TOP_MODULE=%~1"
rem shifts to the main verilog file
shift
for %%A in ("%~1") do set "NAME=%%~nA"

:loop_view_shift
shift
if "%~1" == "" goto :start_execution
for %%B in ("%~1") do set "ADD_NAME=%%~nB"
set "EXTRA_FILES=!EXTRA_FILES! "%ADD_NAME%.v""
goto :loop_view_shift


:parse_build_args
set "MODE_FLAG=build"
rem shifts to the name of the top module
shift
set "TOP_MODULE=%~1"
rem shifts to the main verilog file
shift
for %%A in ("%~1") do set "NAME=%%~nA"

:loop_build_shift
shift
if "%~1" == "" goto :start_execution
for %%B in ("%~1") do set "ADD_NAME=%%~nB"
set "EXTRA_FILES=!EXTRA_FILES! "%ADD_NAME%.v""
goto :loop_build_shift

:parse_burn_args
set "MODE_FLAG=burn"
set "OFL_OPT=-f"
set "OFL_TARGET=Flash-Memory (permanently)"
shift
for %%A in ("%~1") do set "NAME=%%~nA"
goto :start_execution

:parse_flash_args
set "MODE_FLAG=flash"
set "OFL_OPT="
set "OFL_TARGET=SRAM (temporary)"
shift
for %%A in ("%~1") do set "NAME=%%~nA"
goto :start_execution

rem ==============================================================================
rem EXECUTION
rem ==============================================================================
:start_execution
if "%NAME%" == "" goto :usage

if "%MODE_FLAG%" == "test"  goto :run_simulation
if "%MODE_FLAG%" == "view"  goto :run_yosys_view
if "%MODE_FLAG%" == "flash" goto :run_openfpgaloader
if "%MODE_FLAG%" == "burn"  goto :run_openfpgaloader
goto :run_fpga_build


rem ==============================================================================
rem TEST / SIMULATIONS-MODE (-test)
rem ==============================================================================
:run_simulation
echo ===================================================
echo Starting Simulation (Iverilog) for: %NAME%
if not "!EXTRA_FILES!" == "" echo Additional files:          !EXTRA_FILES!
echo ===================================================

rem 1. Testbench HAS TO exist
if not exist "%NAME%_tb.v" (
    echo Error: The Testbench-File "%NAME%_tb.v" was not found.
    exit /b 1
)

if not exist "%BUILD%" mkdir "%BUILD%"

rem 2. Check if main verilog  file exists
set "MAIN_V_FILE="
if exist "%NAME%.v" (
    set "MAIN_V_FILE="%NAME%.v""
)

echo [1/2] Compiling Testbench and all verilog source code files...
rem Compiles the Testbench and the optional main verilog file (if present) and all additional files
iverilog -o "%BUILD%/%NAME%_tb.vvp" "%NAME%_tb.v" !MAIN_V_FILE! !EXTRA_FILES!
if errorlevel 1 exit /b 1

echo [2/2] Execute Simulation (vvp)...
echo ---------------------------------------------------
vvp "%BUILD%/%NAME%_tb.vvp"
echo ---------------------------------------------------
echo Simulation finalized.
exit /b 0


rem ==============================================================================
rem PURE YOSYS SYNTHESE MODE (-view)
rem ==============================================================================
:run_yosys_view
echo ===================================================
echo Starts a pure Yosys-Synthesis for module: %TOP_MODULE%
echo Main file:                %NAME%.v
if not "!EXTRA_FILES!" == "" echo Additional files:          !EXTRA_FILES!
echo ===================================================

if not exist "%NAME%.v" (
    echo Error: The file "%NAME%.v" was not found.
    exit /b 1
)

rem Generating read_verilog commands for Yosys
set "YOSYS_CMD=read_verilog %NAME%.v;"
for %%F in (!EXTRA_FILES!) do (
    set "YOSYS_CMD=!YOSYS_CMD! read_verilog %%~F;"
)

rem Execute Yosys with the parameters
yosys -p "!YOSYS_CMD! synth_gowin -top %TOP_MODULE%"
if errorlevel 1 exit /b 1

echo ===================================================
echo Yosys-Synthesis finished successfully.
echo ===================================================
exit /b 0


rem ==============================================================================
rem HARDWARE FLASH / BURN MODUS (-flash / -burn)
rem ==============================================================================
:run_openfpgaloader
echo ===================================================
echo Starts Programming (openFPGALoader) for: %NAME%
echo Target-File:                %BUILD%/%NAME%.fs
echo Target-Storage:             %OFL_TARGET%
echo ===================================================

if not exist "%BUILD%/%NAME%.fs" (
    echo Error: The Bitstream "%BUILD%/%NAME%.fs" was not found.
    echo Please build the module first with: build.bat -top ^<top_module^> %NAME%
    exit /b 1
)

echo [1/1] Writing Bitstream into %OFL_TARGET% of the FPGA board...
openFPGALoader -b tangnano20k %OFL_OPT% "%BUILD%/%NAME%.fs"
if errorlevel 1 (
    echo Error: Writing with openFPGALoader failed.
    exit /b 1
)

echo ===================================================
echo Success: Bitstream was written into %OFL_TARGET% successfully!
echo ===================================================
exit /b 0


rem ==============================================================================
rem DEFAULT FPGA BUILD-MODE (-top)
rem ==============================================================================
:run_fpga_build
if not exist "%NAME%.cst" (
    echo Error: The matching Constraint-file "%NAME%.cst" was not found.
    exit /b 1
)

if not exist "%BUILD%" mkdir "%BUILD%"

echo ===================================================
echo Starts FPGA Build for: %NAME%
echo Top-Level-Module:           %TOP_MODULE%
if not "!EXTRA_FILES!" == "" echo Additional files:          !EXTRA_FILES!
echo ===================================================

echo [1/3] Synthesis (Yosys)...
set "YOSYS_CMD=read_verilog %NAME%.v;"
for %%F in (!EXTRA_FILES!) do (
    set "YOSYS_CMD=!YOSYS_CMD! read_verilog %%~F;"
)
yosys -q -p "!YOSYS_CMD! synth_gowin -top %TOP_MODULE% -json %BUILD%/%NAME%.json"
if errorlevel 1 exit /b 1

echo [2/3] Place ^& Route (nextpnr)...
nextpnr-himbaechel --json "%BUILD%/%NAME%.json" --write "%BUILD%/%NAME%_pnr.json" --device %DEVICE% --vopt family=%FAMILY% --vopt cst="%NAME%.cst" --freq %FREQ%
if errorlevel 1 exit /b 1

echo [3/3] Pack (gowin_pack)...
gowin_pack -d %FAMILY% -o "%BUILD%/%NAME%.fs" "%BUILD%/%NAME%_pnr.json"
if errorlevel 1 exit /b 1

echo ===================================================
echo Success: Bitstream created "%BUILD%/%NAME%.fs"
echo ===================================================
exit /b 0


:clean
echo Cleans the Build folder...
if exist "%BUILD%" rmdir /s /q "%BUILD%"
echo Cleansing done.
exit /b 0

:usage
echo Usage:
echo   Default FPGA-Build:   build.bat -top ^<top_module^> ^<main file^> [additional file1 ...]
echo   Pure Yosys Synthesis: build.bat -view -top ^<top_module^> ^<main file^> [additional file1 ...]
echo   Simulation-Mode:      build.bat -test ^<main file^> [additional file1 ...]
echo   Flash-Modus (SRAM):   build.bat -flash ^<main file^>
echo   Flash-Modus (Flash):  build.bat -burn ^<main file^>
echo.
echo Examples:
echo   build.bat -view -top flipflop flipflop
echo   build.bat -test frame raster pattern
echo   build.bat -top top board timer computer cpu alu ram rom
echo   build.bat -flash board
echo   build.bat -burn board
echo.
echo For clean up: build.bat clean
exit /b 1
