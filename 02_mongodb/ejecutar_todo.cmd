@echo off
rem Matricula Clara | TB2 | Ejecuta en orden los cuatro scripts de MongoDB.
rem Uso: ejecutar_todo.cmd [uri]      (por defecto mongodb://localhost:27017)
rem Requiere mongosh en el PATH. Trabaja solo sobre la base matricula_clara_tb2.
setlocal
cd /d "%~dp0"
set URI=%1
if "%URI%"=="" set URI=mongodb://localhost:27017
for %%S in (01_crear_colecciones.js 02_cargar_datos.js 03_pruebas_validacion.js 04_consultas.js) do (
    echo == %%S
    mongosh "%URI%" --quiet --file %%S
    if errorlevel 1 (
        echo FALLO en %%S
        exit /b 1
    )
)
endlocal
