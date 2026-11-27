-- Matrícula Clara | TB2 | Demostración en SQL Server para la sustentación (5 a 6 minutos)
-- Ejecutar por bloques en SSMS (seleccionar el bloque y presionar F5), en el orden indicado.
-- La demostración CONFIRMA cambios reales sobre un estudiante nuevo que todavía no tiene matrícula.
-- Antes y después de la exposición: ejecutar 01_sql_server\reconstruir_base.cmd para partir del estado inicial.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
EXEC dbo.usp_sincronizar_secuencias;
GO

/* ---------- PASO 1. La oferta que ve el estudiante (consulta S01) ---------- */
SELECT s.id_seccion, s.codigo AS seccion, s.tipo_dictado, s.capacidad, dbo.fn_vacantes_seccion(s.id_seccion) AS vacantes
FROM dbo.seccion s
JOIN dbo.curso c ON c.id_curso = s.id_curso
JOIN dbo.periodo_academico p ON p.id_periodo_academico = s.id_periodo_academico
WHERE p.codigo = '2026-20' AND c.codigo = 'PRG101' AND s.estado = 'ABIERTA'
ORDER BY s.codigo;
GO

/* ---------- PASO 2. Matrícula válida: cabecera + curso + inscripción inicial en una transacción ---------- */
-- Estudiante: el primer ingresante de 2026 sin matrícula. Sección: la primera de PRG101 con vacantes y bloques.
DECLARE @id_estudiante INT, @id_seccion INT, @id_mat INT, @id_det INT, @id_ins INT;
SELECT TOP (1) @id_estudiante = e.id_estudiante
FROM dbo.estudiante e
WHERE NOT EXISTS (SELECT 1 FROM dbo.matricula m WHERE m.id_estudiante = e.id_estudiante)
  AND NOT EXISTS (SELECT 1 FROM dbo.antecedente_academico a WHERE a.id_estudiante = e.id_estudiante)
ORDER BY e.id_estudiante;
SELECT TOP (1) @id_seccion = s.id_seccion
FROM dbo.seccion s JOIN dbo.curso c ON c.id_curso = s.id_curso
WHERE s.id_periodo_academico = 3 AND c.codigo = 'PRG101' AND s.estado = 'ABIERTA' AND s.tipo_dictado = 'SINCRONA'
  AND dbo.fn_vacantes_seccion(s.id_seccion) > 0
ORDER BY s.codigo;

SELECT 'antes' AS momento, dbo.fn_vacantes_seccion(@id_seccion) AS vacantes_de_la_seccion;
EXEC dbo.usp_matricular_curso @id_estudiante = @id_estudiante, @id_seccion = @id_seccion, @id_plan_estudio = 2,
     @fecha_operacion = '2026-08-20T09:00:00',
     @id_matricula = @id_mat OUTPUT, @id_detalle_matricula = @id_det OUTPUT, @id_inscripcion_seccion = @id_ins OUTPUT;
SELECT 'después' AS momento, dbo.fn_vacantes_seccion(@id_seccion) AS vacantes_de_la_seccion,
       @id_mat AS id_matricula, @id_det AS id_detalle_matricula, @id_ins AS id_inscripcion_seccion;
SELECT e.codigo AS estudiante, h.* FROM dbo.estudiante e CROSS APPLY dbo.fn_horario_estudiante(e.codigo, '2026-20') h
WHERE e.id_estudiante = @id_estudiante;
GO

/* ---------- PASO 3. Reglas que rechazan: cada intento falla con su mensaje y no deja datos a medias ---------- */
DECLARE @id_estudiante INT = (SELECT TOP (1) m.id_estudiante FROM dbo.matricula m ORDER BY m.id_matricula DESC);
DECLARE @id_matricula INT = (SELECT TOP (1) m.id_matricula FROM dbo.matricula m ORDER BY m.id_matricula DESC);
DECLARE @sec INT;

-- 3a. El mismo curso por segunda vez
SELECT TOP (1) @sec = s.id_seccion FROM dbo.seccion s JOIN dbo.curso c ON c.id_curso = s.id_curso
WHERE s.id_periodo_academico = 3 AND c.codigo = 'PRG101' AND s.estado = 'ABIERTA' ORDER BY s.codigo DESC;
BEGIN TRY
    EXEC dbo.usp_matricular_curso @id_estudiante = @id_estudiante, @id_seccion = @sec, @fecha_operacion = '2026-08-20T09:05:00';
END TRY BEGIN CATCH PRINT CONCAT('3a. Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH

-- 3b. Un curso con prerrequisito pendiente (BDD201 exige PRG101 en el plan ISW-2026)
SELECT TOP (1) @sec = s.id_seccion FROM dbo.seccion s JOIN dbo.curso c ON c.id_curso = s.id_curso
WHERE s.id_periodo_academico = 3 AND c.codigo = 'BDD201' AND s.estado = 'ABIERTA' AND dbo.fn_vacantes_seccion(s.id_seccion) > 0 ORDER BY s.codigo;
BEGIN TRY
    EXEC dbo.usp_matricular_curso @id_estudiante = @id_estudiante, @id_seccion = @sec, @fecha_operacion = '2026-08-20T09:06:00';
END TRY BEGIN CATCH PRINT CONCAT('3b. Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH

-- 3c. Una sección sin vacantes (cupo)
SELECT TOP (1) @sec = s.id_seccion FROM dbo.seccion s JOIN dbo.curso c ON c.id_curso = s.id_curso
WHERE s.id_periodo_academico = 3 AND c.codigo IN ('MAT101', 'COM101', 'HUM101', 'ING101') AND s.estado = 'ABIERTA'
  AND dbo.fn_vacantes_seccion(s.id_seccion) = 0 ORDER BY s.id_seccion;
BEGIN TRY
    EXEC dbo.usp_matricular_curso @id_estudiante = @id_estudiante, @id_seccion = @sec, @fecha_operacion = '2026-08-20T09:07:00';
END TRY BEGIN CATCH PRINT CONCAT('3c. Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH

-- 3d. Una sección que se cruza con el horario ya matriculado
SELECT TOP (1) @sec = s.id_seccion FROM dbo.seccion s JOIN dbo.curso c ON c.id_curso = s.id_curso
WHERE s.id_periodo_academico = 3 AND c.codigo IN ('MAT101', 'COM101', 'HUM101', 'ING101') AND s.estado = 'ABIERTA'
  AND dbo.fn_vacantes_seccion(s.id_seccion) > 0
  AND EXISTS (SELECT 1 FROM dbo.fn_cruces_horario(@id_matricula, s.id_seccion, NULL)) ORDER BY s.id_seccion;
BEGIN TRY
    EXEC dbo.usp_matricular_curso @id_estudiante = @id_estudiante, @id_seccion = @sec, @fecha_operacion = '2026-08-20T09:08:00';
END TRY BEGIN CATCH PRINT CONCAT('3d. Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH

SELECT COUNT(*) AS cursos_en_la_matricula_tras_los_cuatro_rechazos FROM dbo.detalle_matricula WHERE id_matricula = @id_matricula;
GO

/* ---------- PASO 4. Cambio de sección: solicitud, reporte con cursor y resolución del gestor ---------- */
DECLARE @id_matricula INT = (SELECT TOP (1) m.id_matricula FROM dbo.matricula m ORDER BY m.id_matricula DESC);
DECLARE @id_estudiante INT = (SELECT id_estudiante FROM dbo.matricula WHERE id_matricula = @id_matricula);
DECLARE @id_ins INT, @id_det INT, @origen INT, @destino INT, @gestor INT, @id_sol INT, @estado VARCHAR(10), @id_nueva INT;
SELECT @id_ins = i.id_inscripcion_seccion, @id_det = d.id_detalle_matricula, @origen = i.id_seccion
FROM dbo.detalle_matricula d JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.fecha_fin IS NULL
WHERE d.id_matricula = @id_matricula;
SELECT TOP (1) @destino = s.id_seccion, @gestor = s.id_gestor_matricula
FROM dbo.seccion s JOIN dbo.seccion o ON o.id_seccion = @origen AND o.id_curso = s.id_curso AND o.id_periodo_academico = s.id_periodo_academico
WHERE s.id_seccion <> @origen AND s.estado = 'ABIERTA' AND dbo.fn_vacantes_seccion(s.id_seccion) > 0 ORDER BY s.codigo DESC;

EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = @id_estudiante, @id_inscripcion_seccion_origen = @id_ins,
     @id_seccion_destino = @destino, @motivo = N'Demostración: prefiero el otro horario.',
     @fecha_operacion = '2026-08-20T10:00:00', @id_solicitud_cambio = @id_sol OUTPUT;
SELECT @id_sol AS solicitud_registrada, estado FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol;

-- Reporte con cursor e IF/ELSE: la solicitud nueva aparece al final, con su diagnóstico.
EXEC dbo.usp_reporte_solicitudes_pendientes @codigo_periodo = '2026-20', @fecha_referencia = '2026-08-20T10:30:00';

-- El gestor responsable de la sección de destino aprueba.
EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = @gestor, @decision = 'APROBAR',
     @fecha_operacion = '2026-08-20T11:00:00', @estado_final = @estado OUTPUT, @id_inscripcion_nueva = @id_nueva OUTPUT;
SELECT @estado AS estado_final, @id_nueva AS nueva_inscripcion;

-- Historial: la versión anterior queda cerrada y la nueva vigente, en el mismo instante.
SELECT i.id_inscripcion_seccion, s.codigo AS seccion, i.fecha_inicio, i.fecha_fin, i.id_solicitud_cambio
FROM dbo.inscripcion_seccion i JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
WHERE i.id_detalle_matricula = @id_det ORDER BY i.fecha_inicio;

-- Trigger de control: el historial no se borra.
BEGIN TRY
    DELETE FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_nueva;
END TRY BEGIN CATCH PRINT CONCAT('Trigger: error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH
GO

/* ---------- PASO 5. Reporte con HAVING, subconsultas y manejo de errores ---------- */
EXEC dbo.usp_reporte_ocupacion_secciones @codigo_periodo = '2026-20', @porcentaje_minimo = 100;
BEGIN TRY
    EXEC dbo.usp_reporte_ocupacion_secciones @codigo_periodo = '2099-10';
END TRY BEGIN CATCH PRINT CONCAT('Manejo de errores: ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()); END CATCH
GO

/* ---------- PASO 6. Plan de ejecución: activar "Incluir plan de ejecución real" (Ctrl+M) y ejecutar ---------- */
DECLARE @id_seccion INT = (SELECT TOP (1) s.id_seccion FROM dbo.seccion s JOIN dbo.curso c ON c.id_curso = s.id_curso
                           WHERE s.id_periodo_academico = 3 AND c.codigo = 'BDD201' AND s.estado = 'ABIERTA' ORDER BY s.codigo);
SET STATISTICS IO ON;
SELECT COUNT(*) AS inscritos_vigentes FROM dbo.inscripcion_seccion WHERE id_seccion = @id_seccion AND fecha_fin IS NULL;
SET STATISTICS IO OFF;
-- Esperado: Index Seek sobre ix_inscripcion_seccion_seccion_vigente y 2 lecturas lógicas (antes del índice: 105).
GO
