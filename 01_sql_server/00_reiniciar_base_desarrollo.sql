-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 00 (opcional): elimina la base de DESARROLLO MatriculaClara_TB2_Dev para reconstruirla desde cero.
-- Solo actúa sobre esa base. No toca matriculaclara_tb1_prueba ni ninguna otra.
-- Usar cuando se quiera volver al estado inicial: después ejecutar 01, 02, 03, 04, 05 y 06 en ese orden.
USE master;
GO
IF DB_ID(N'MatriculaClara_TB2_Dev') IS NOT NULL
BEGIN
    ALTER DATABASE MatriculaClara_TB2_Dev SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE MatriculaClara_TB2_Dev;
    PRINT N'BASE_DE_DESARROLLO_ELIMINADA';
END
ELSE
    PRINT N'La base MatriculaClara_TB2_Dev no existe; no hay nada que eliminar.';
GO
