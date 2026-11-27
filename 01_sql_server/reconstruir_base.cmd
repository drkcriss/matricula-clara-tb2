@echo off
rem Matricula Clara | TB2 | Reconstruye la base de DESARROLLO MatriculaClara_TB2_Dev desde cero.
rem Ejecuta en orden: 00 reinicio, 01 esquema, 02 verificacion, 03 carga, 04 verificacion de datos,
rem 05 objetos programables y 06 optimizacion. Tarda alrededor de un minuto.
rem Uso: reconstruir_base.cmd [servidor]   (por defecto, la instancia local ".")
rem Requiere sqlcmd y permiso para crear bases. Solo toca MatriculaClara_TB2_Dev.
setlocal
cd /d "%~dp0"
set SERVIDOR=%1
if "%SERVIDOR%"=="" set SERVIDOR=.
for %%S in (00_reiniciar_base_desarrollo.sql 01_crear_base_y_esquema.sql 02_verificar_esquema.sql 03_cargar_datos.sql 04_verificar_datos.sql 05_objetos_programables.sql 06_optimizacion_plan_ejecucion.sql) do (
    echo == %%S
    sqlcmd -S %SERVIDOR% -E -C -I -b -f 65001 -i %%S -o "%TEMP%\matriculaclara_%%~nS.log"
    if errorlevel 1 (
        echo FALLO en %%S. Revisar "%TEMP%\matriculaclara_%%~nS.log"
        exit /b 1
    )
)
echo BASE_RECONSTRUIDA: MatriculaClara_TB2_Dev lista. Registros en %TEMP%\matriculaclara_*.log
endlocal
