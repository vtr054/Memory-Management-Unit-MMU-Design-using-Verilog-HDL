@echo off
rem ============================================================================
rem Project Name: Memory Management Unit (MMU) Design using Verilog HDL
rem Script Name:  run_sim.bat
rem Description:  A helper script to compile and run the MMU simulation 
rem               using Icarus Verilog, ModelSim, or Xilinx Vivado.
rem ============================================================================

echo ============================================================================
echo   Memory Management Unit (MMU) Simulation Automation Tool
echo ============================================================================
echo.
echo Select simulation tool:
echo [1] Icarus Verilog (iverilog) + GTKWave
echo [2] ModelSim / QuestaSim (vlib, vlog, vsim)
echo [3] Xilinx Vivado xsim (xvlog, xelab, xsim)
echo [4] Exit
echo.

set /p choice="Enter option (1-4): "

if "%choice%"=="1" goto iverilog
if "%choice%"=="2" goto modelsim
if "%choice%"=="3" goto vivado
if "%choice%"=="4" goto end
goto error

:iverilog
echo.
echo [INFO] Compiling design and testbench using iverilog...
iverilog -o mmu_sim.vvp ..\rtl\mmu.v ..\tb\tb_mmu.v
if %errorlevel% neq 0 (
    echo [ERROR] Compilation failed! Ensure iverilog is in your PATH.
    pause
    goto end
)
echo [INFO] Running simulation using vvp...
vvp mmu_sim.vvp
if %errorlevel% neq 0 (
    echo [ERROR] Simulation run failed!
    pause
    goto end
)
echo [INFO] Simulation finished. Waveform file 'mmu_simulation.vcd' generated.
echo [INFO] Launching GTKWave...
gtkwave mmu_simulation.vcd
goto end

:modelsim
echo.
echo [INFO] Setting up ModelSim workspace...
if not exist work vlib work
echo [INFO] Compiling RTL and Testbench...
vlog -work work ..\rtl\mmu.v ..\tb\tb_mmu.v
if %errorlevel% neq 0 (
    echo [ERROR] ModelSim compilation failed!
    pause
    goto end
)
echo [INFO] Running simulation in console mode...
vsim -c -do "run -all; quit" work.tb_mmu
if %errorlevel% neq 0 (
    echo [ERROR] ModelSim simulation failed!
)
goto end

:vivado
echo.
echo [INFO] Compiling files with Xilinx xvlog...
call xvlog ..\rtl\mmu.v ..\tb\tb_mmu.v
if %errorlevel% neq 0 (
    echo [ERROR] xvlog failed! Ensure Vivado is configured in your command line.
    pause
    goto end
)
echo [INFO] Elaborating design with Xilinx xelab...
call xelab -debug typical tb_mmu -s mmu_sim_snapshot
if %errorlevel% neq 0 (
    echo [ERROR] xelab failed!
    pause
    goto end
)
echo [INFO] Simulating with Xilinx xsim...
call xsim mmu_sim_snapshot -runall
if %errorlevel% neq 0 (
    echo [ERROR] xsim failed!
)
goto end

:error
echo [ERROR] Invalid choice. Exiting.
pause

:end
echo.
echo Done.
echo ============================================================================
