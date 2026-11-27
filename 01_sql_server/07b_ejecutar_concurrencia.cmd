@echo off
rem Matricula Clara | TB2 | Caso CP03: dos sesiones compiten por la ultima vacante.
rem Prepara los datos de prueba, lanza la sesion A en segundo plano, espera 2 segundos y ejecuta la sesion B.
rem Uso: 07b_ejecutar_concurrencia.cmd [servidor]   (por defecto, la instancia local ".")
rem Despues de esta prueba hay que ejecutar reconstruir_base.cmd para volver al estado inicial.
setlocal
cd /d "%~dp0"
set SERVIDOR=%1
if "%SERVIDOR%"=="" set SERVIDOR=.
set REG_A=%TEMP%\matriculaclara_sesion_A.log
set REG_B=%TEMP%\matriculaclara_sesion_B.log
del "%REG_A%" "%REG_B%" 2>nul

echo ===== PREPARACION =====
sqlcmd -S %SERVIDOR% -E -C -I -b -f 65001 -W -s "|" -i 07b_concurrencia_preparar.sql
if errorlevel 1 exit /b 1

start "Sesion A" /b sqlcmd -S %SERVIDOR% -E -C -I -f 65001 -i 07b_concurrencia_sesion_A.sql -o "%REG_A%"
ping -n 3 127.0.0.1 >nul
sqlcmd -S %SERVIDOR% -E -C -I -f 65001 -i 07b_concurrencia_sesion_B.sql -o "%REG_B%"
ping -n 4 127.0.0.1 >nul

echo ===== SESION A =====
type "%REG_A%"
echo ===== SESION B =====
type "%REG_B%"
echo ===== ESTADO FINAL =====
sqlcmd -S %SERVIDOR% -E -C -I -f 65001 -W -s "|" -i 07b_concurrencia_verificar.sql
echo.
echo Para volver al estado inicial: reconstruir_base.cmd
endlocal
