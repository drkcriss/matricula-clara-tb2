-- Matrícula Clara | TB2 | Caso CP03 con dos sesiones reales | PREPARACIÓN
-- Crea y CONFIRMA los datos de la prueba: dos estudiantes de prueba (P900001 y P900002) y una sección de
-- PRG101 con una sola vacante (código ZC1, periodo 2026-20, asíncrona para que no intervengan los horarios).
-- A diferencia del script 07, esta prueba necesita datos confirmados: dos conexiones distintas deben verlos.
-- Después de la prueba hay que ejecutar reconstruir_base.cmd para volver al estado inicial.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF EXISTS (SELECT 1 FROM dbo.seccion WHERE id_seccion = 900001)
BEGIN
    RAISERROR(N'La prueba ya fue preparada o ejecutada en esta base. Reconstruir la base antes de repetirla.', 16, 1);
    RETURN;
END

BEGIN TRANSACTION;
    INSERT INTO dbo.estudiante (id_estudiante, codigo, nombres, apellidos, correo) VALUES
        (900001, 'P900001', N'Estudiante A', N'De Prueba', N'p900001@pruebas.matriculaclara.example'),
        (900002, 'P900002', N'Estudiante B', N'De Prueba', N'p900002@pruebas.matriculaclara.example');

    INSERT INTO dbo.seccion (id_seccion, id_curso, id_periodo_academico, codigo, capacidad, tipo_dictado, id_gestor_matricula)
    SELECT 900001, c.id_curso, p.id_periodo_academico, 'ZC1', 1, 'ASINCRONA', 1
    FROM dbo.curso c CROSS JOIN dbo.periodo_academico p
    WHERE c.codigo = 'PRG101' AND p.codigo = '2026-20';

    INSERT INTO dbo.asignacion_docente (id_asignacion_docente, id_docente, id_seccion) VALUES (900001, 1, 900001);
    UPDATE dbo.seccion SET estado = 'ABIERTA' WHERE id_seccion = 900001;      -- el trigger de oferta valida la apertura
COMMIT TRANSACTION;

SELECT s.codigo AS seccion_de_prueba, s.capacidad, dbo.fn_vacantes_seccion(s.id_seccion) AS vacantes, s.estado
FROM dbo.seccion s WHERE s.id_seccion = 900001;
PRINT N'PRUEBA_PREPARADA: una vacante para dos estudiantes';
GO
