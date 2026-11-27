-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 07: pruebas de los procedimientos y triggers (casos CP01-CP17 del Anexo B del informe y casos complementarios).
-- Cada caso prepara sus propios datos de prueba (estudiantes 900001-900002 y secciones 9000xx), ejecuta la operación,
-- anota el resultado y REVIERTE la transacción: la base queda igual que antes de ejecutar el script.
-- El caso CP10 trabaja sobre una solicitud real pendiente y simula un fallo técnico con un trigger temporal
-- que se elimina al terminar. La prueba de concurrencia (CP03 con dos sesiones) está en 07b_concurrencia_*.sql.
-- Resultado: una fila por caso con lo esperado, lo obtenido y la columna "conforme" (SI / NO).
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('tempdb..#crear_seccion_prueba') IS NOT NULL DROP PROCEDURE #crear_seccion_prueba;
IF OBJECT_ID('tempdb..#crear_estudiante_prueba') IS NOT NULL DROP PROCEDURE #crear_estudiante_prueba;
IF OBJECT_ID('tempdb..#aprobar_curso_prueba') IS NOT NULL DROP PROCEDURE #aprobar_curso_prueba;
DROP TRIGGER IF EXISTS dbo.tr_prueba_fallo_tecnico;
GO
-- Sección de prueba del periodo 2026-20: nace en BORRADOR, recibe docente y bloque, y recién entonces se abre
-- (el trigger tr_seccion_oferta valida esa apertura).
CREATE PROCEDURE #crear_seccion_prueba
    @id_seccion INT, @id_curso INT, @codigo VARCHAR(20), @capacidad SMALLINT, @tipo VARCHAR(12),
    @dia TINYINT = NULL, @inicio TIME(0) = NULL, @fin TIME(0) = NULL, @abrir BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.seccion (id_seccion, id_curso, id_periodo_academico, codigo, capacidad, tipo_dictado, id_gestor_matricula)
    VALUES (@id_seccion, @id_curso, 3, @codigo, @capacidad, @tipo, 1);
    INSERT INTO dbo.asignacion_docente (id_asignacion_docente, id_docente, id_seccion) VALUES (@id_seccion, 1, @id_seccion);
    IF @dia IS NOT NULL
        INSERT INTO dbo.bloque_horario (id_bloque_horario, id_seccion, dia_semana, hora_inicio, hora_fin)
        VALUES (@id_seccion, @id_seccion, @dia, @inicio, @fin);
    IF @abrir = 1
        UPDATE dbo.seccion SET estado = 'ABIERTA' WHERE id_seccion = @id_seccion;
END
GO
CREATE PROCEDURE #crear_estudiante_prueba @id INT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.estudiante (id_estudiante, codigo, nombres, apellidos, correo)
    VALUES (@id, CONCAT('P', @id), N'Estudiante', N'De Prueba', CONCAT(N'p', @id, N'@pruebas.matriculaclara.example'));
END
GO
CREATE PROCEDURE #aprobar_curso_prueba @id_estudiante INT, @id_curso INT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.antecedente_academico (id_antecedente_academico, id_estudiante, id_curso, fecha_aprobacion, referencia_validacion)
    VALUES (900000 + @id_curso, @id_estudiante, @id_curso, '20260718', N'ACTA-PRUEBA');
END
GO

DECLARE @resultado TABLE (orden INT IDENTITY(1,1) PRIMARY KEY, caso VARCHAR(6), descripcion NVARCHAR(170),
                          esperado NVARCHAR(110), obtenido NVARCHAR(500), conforme CHAR(2));
DECLARE @err INT, @msg NVARCHAR(500), @ok BIT;
DECLARE @t_mat DATETIME = '2026-08-20T09:00:00',      -- dentro de la ventana de matrícula y de cambios de 2026-20
        @t_sol DATETIME = '2026-08-20T10:00:00',
        @t_res DATETIME = '2026-08-20T11:00:00';
DECLARE @id_mat INT, @id_mat2 INT, @id_det INT, @id_ins INT, @id_ins2 INT, @id_sol INT, @id_nueva INT,
        @estado VARCHAR(10), @n1 INT, @n2 INT, @n3 INT, @v1 INT, @v2 INT, @sec INT, @cap INT, @est INT,
        @fin DATETIME, @gestor INT, @motivo NVARCHAR(500);
DECLARE @PRG101 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'PRG101'),
        @PRG102 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'PRG102'),
        @PRG201 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'PRG201'),
        @MAT101 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'MAT101'),
        @MAT102 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'MAT102'),
        @MAT103 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'MAT103'),
        @COM101 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'COM101'),
        @COM102 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'COM102'),
        @BDD201 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'BDD201'),
        @SWE201 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'SWE201'),
        @EST201 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'EST201'),
        @FIS101 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'FIS101'),
        @CCO101 INT = (SELECT id_curso FROM dbo.curso WHERE codigo = 'CCO101');

/* ------------------------------------------------------------------ T01. Matrícula válida */
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    SET @v1 = dbo.fn_vacantes_seccion(900001);
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat,
         @id_matricula = @id_mat OUTPUT, @id_detalle_matricula = @id_det OUTPUT, @id_inscripcion_seccion = @id_ins OUTPUT;
    SELECT @n1 = COUNT(*) FROM dbo.matricula WHERE id_estudiante = 900001 AND id_periodo_academico = 3;
    SELECT @n2 = COUNT(*) FROM dbo.detalle_matricula WHERE id_matricula = @id_mat;
    SELECT @n3 = COUNT(*) FROM dbo.inscripcion_seccion WHERE id_detalle_matricula = @id_det AND fecha_fin IS NULL AND id_solicitud_cambio IS NULL;
    SET @v2 = dbo.fn_vacantes_seccion(900001);
    SET @msg = CONCAT(N'cabeceras=', @n1, N'; cursos=', @n2, N'; inscripción inicial vigente=', @n3, N'; vacantes ', @v1, N' -> ', @v2);
    SET @ok = IIF(@n1 = 1 AND @n2 = 1 AND @n3 = 1 AND @v2 = @v1 - 1, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('T01', N'Matrícula válida: crea cabecera, curso e inscripción inicial', N'1 cabecera, 1 curso, 1 inscripción vigente, 1 vacante menos', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP01. Una matrícula por estudiante y periodo */
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900002, @MAT101, 'ZP2', 2, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_matricula = @id_mat OUTPUT;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900002, @fecha_operacion = @t_mat, @id_matricula = @id_mat2 OUTPUT;
    SELECT @n1 = COUNT(*) FROM dbo.matricula WHERE id_estudiante = 900001 AND id_periodo_academico = 3;
    SELECT @n2 = COUNT(*) FROM dbo.detalle_matricula WHERE id_matricula = @id_mat;
    SET @msg = CONCAT(N'cabeceras=', @n1, N'; cursos en la misma cabecera=', @n2, N'; misma cabecera=', IIF(@id_mat = @id_mat2, N'sí', N'no'));
    SET @ok = IIF(@n1 = 1 AND @n2 = 2 AND @id_mat = @id_mat2, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP01a', N'Agregar un segundo curso reutiliza la cabecera del periodo', N'1 cabecera con 2 cursos', @msg, IIF(@ok = 1, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    INSERT INTO dbo.matricula (id_matricula, id_estudiante, id_periodo_academico, id_plan_estudio, fecha_registro)
    VALUES (900001, 900001, 3, 2, @t_mat);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP01b', N'Insertar directamente una segunda matrícula del mismo estudiante y periodo', N'Error 2627 (UNIQUE uq_matricula_1)', @msg, IIF(@err = 2627, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP02. El mismo curso no se repite en la matrícula */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900007, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP02a', N'Matricular el mismo curso por segunda vez (otra sección)', N'Error 52009', @msg, IIF(@err = 52009, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_matricula = @id_mat OUTPUT;
    INSERT INTO dbo.detalle_matricula (id_detalle_matricula, id_matricula, id_curso, fecha_registro) VALUES (900001, @id_mat, @PRG101, @t_mat);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP02b', N'Insertar directamente el mismo curso dos veces en el detalle', N'Error 2627 (UNIQUE uq_detalle_matricula_1)', @msg, IIF(@err = 2627, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP03. Cupo (secuencial; la versión con dos sesiones está en 07b) */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_estudiante_prueba 900002;
    EXEC #crear_seccion_prueba 900003, @PRG101, 'ZP3', 1, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900003, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900002, @id_seccion = 900003, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP03a', N'Segundo estudiante pide la única vacante ya ocupada', N'Error 52013', @msg, IIF(@err = 52013, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_estudiante_prueba 900002;
    EXEC #crear_seccion_prueba 900003, @PRG101, 'ZP3', 1, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900003, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    -- escritura directa, sin pasar por el procedimiento: el trigger de cupo es la última barrera
    INSERT INTO dbo.matricula (id_matricula, id_estudiante, id_periodo_academico, id_plan_estudio, fecha_registro) VALUES (900002, 900002, 3, 2, @t_mat);
    INSERT INTO dbo.detalle_matricula (id_detalle_matricula, id_matricula, id_curso, fecha_registro) VALUES (900002, 900002, @PRG101, @t_mat);
    INSERT INTO dbo.inscripcion_seccion (id_inscripcion_seccion, id_detalle_matricula, id_seccion, id_solicitud_cambio, fecha_inicio, fecha_fin)
    VALUES (900002, 900002, 900003, NULL, @t_mat, NULL);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP03b', N'INSERT directo en una sección llena (sin usar el procedimiento)', N'Error 53002 (trigger de cupo)', @msg, IIF(@err = 53002, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP04 y CP05. Cruce de horarios */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900004, @MAT101, 'ZP4', 2, 'SINCRONA', 1, '19:00', '21:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900004, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP04', N'Bloques lunes 18:00-20:00 y lunes 19:00-21:00', N'Error 52014 (cruce de horario)', @msg, IIF(@err = 52014, 'SI', 'NO'));

SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900005, @MAT101, 'ZP5', 2, 'SINCRONA', 1, '20:00', '22:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_matricula = @id_mat OUTPUT;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900005, @fecha_operacion = @t_mat;
    SELECT @n1 = COUNT(*) FROM dbo.detalle_matricula WHERE id_matricula = @id_mat;
    SET @msg = CONCAT(N'cursos matriculados=', @n1, N' (18:00-20:00 y 20:00-22:00 del mismo día)');
    SET @ok = IIF(@n1 = 2, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP05', N'Bloques lunes 18:00-20:00 y lunes 20:00-22:00', N'Compatibles: 2 cursos matriculados', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP06. Destino de otro curso o de otro periodo */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900002, @MAT101, 'ZP2', 2, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900002,
         @motivo = N'Prueba: destino de otro curso.', @fecha_operacion = @t_sol;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP06a', N'Solicitar cambio hacia una sección de otro curso', N'Error 52108', @msg, IIF(@err = 52108, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    SELECT TOP (1) @sec = id_seccion FROM dbo.seccion WHERE id_curso = @PRG101 AND id_periodo_academico = 2 ORDER BY id_seccion;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = @sec,
         @motivo = N'Prueba: destino de otro periodo.', @fecha_operacion = @t_sol;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP06b', N'Solicitar cambio hacia una sección del mismo curso en otro periodo', N'Error 52108', @msg, IIF(@err = 52108, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP07. Prerrequisitos circulares y de otro plan */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    -- En el plan ISW-2026: A = COM101, B = ING101, C = HUM101 (ninguno tiene prerrequisitos).
    DECLARE @A INT = (SELECT id_curso_plan FROM dbo.curso_plan WHERE id_plan_estudio = 2 AND id_curso = @COM101),
            @B INT = (SELECT cp.id_curso_plan FROM dbo.curso_plan cp JOIN dbo.curso c ON c.id_curso = cp.id_curso WHERE cp.id_plan_estudio = 2 AND c.codigo = 'ING101'),
            @C INT = (SELECT cp.id_curso_plan FROM dbo.curso_plan cp JOIN dbo.curso c ON c.id_curso = cp.id_curso WHERE cp.id_plan_estudio = 2 AND c.codigo = 'HUM101');
    INSERT INTO dbo.prerrequisito (id_prerrequisito, id_curso_plan_objetivo, id_curso_plan_requerido) VALUES (900001, @A, @B);   -- A exige B
    INSERT INTO dbo.prerrequisito (id_prerrequisito, id_curso_plan_objetivo, id_curso_plan_requerido) VALUES (900002, @B, @C);   -- B exige C
    INSERT INTO dbo.prerrequisito (id_prerrequisito, id_curso_plan_objetivo, id_curso_plan_requerido) VALUES (900003, @C, @A);   -- C exige A: cierra el ciclo
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP07a', N'Crear A exige B, B exige C y luego C exige A en el mismo plan', N'Error 53022 en la última fila', @msg, IIF(@err = 53022, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.prerrequisito (id_prerrequisito, id_curso_plan_objetivo, id_curso_plan_requerido)
    SELECT 900004, o.id_curso_plan, q.id_curso_plan
    FROM dbo.curso_plan o CROSS JOIN dbo.curso_plan q
    WHERE o.id_plan_estudio = 2 AND o.id_curso = @COM101 AND q.id_plan_estudio = 1 AND q.id_curso = @PRG101;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP07b', N'Prerrequisito entre cursos de dos planes distintos', N'Error 53021', @msg, IIF(@err = 53021, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP08. Falta uno de dos prerrequisitos */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #aprobar_curso_prueba 900001, @PRG101;
    EXEC #aprobar_curso_prueba 900001, @MAT101;
    EXEC #aprobar_curso_prueba 900001, @PRG102;                 -- PRG201 exige PRG102 y MAT103; MAT103 no está aprobado
    EXEC #crear_seccion_prueba 900006, @PRG201, 'ZP6', 2, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900006, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP08', N'Matricular PRG201 con PRG102 aprobado y MAT103 pendiente', N'Error 52011 que nombra MAT103', @msg, IIF(@err = 52011 AND @msg LIKE N'%MAT103%' AND @msg NOT LIKE N'%PRG102%', 'SI', 'NO'));

/* ------------------------------------------------------------------ CP09. Cambio viable */
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat,
         @id_matricula = @id_mat OUTPUT, @id_detalle_matricula = @id_det OUTPUT, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007,
         @motivo = N'Prueba: cambio viable.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = 1, @decision = 'APROBAR',
         @fecha_operacion = @t_res, @estado_final = @estado OUTPUT, @id_inscripcion_nueva = @id_nueva OUTPUT;
    SELECT @fin = fecha_fin FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
    SELECT @n1 = COUNT(*) FROM dbo.inscripcion_seccion
    WHERE id_inscripcion_seccion = @id_nueva AND id_detalle_matricula = @id_det AND id_seccion = 900007
      AND id_solicitud_cambio = @id_sol AND fecha_inicio = @t_res AND fecha_fin IS NULL;
    SELECT @n2 = COUNT(*) FROM dbo.solicitud_cambio
    WHERE id_solicitud_cambio = @id_sol AND estado = 'APROBADA' AND fecha_resolucion = @t_res AND id_gestor_matricula = 1;
    SELECT @n3 = COUNT(*) FROM dbo.detalle_matricula WHERE id_matricula = @id_mat;
    SET @v1 = dbo.fn_vacantes_seccion(900001); SET @v2 = dbo.fn_vacantes_seccion(900007);
    SET @msg = CONCAT(N'estado=', @estado, N'; origen cerrado en t=', IIF(@fin = @t_res, N'sí', N'no'), N'; destino vigente con la solicitud=', @n1,
                      N'; solicitud con gestor y fecha=', @n2, N'; cursos del detalle=', @n3, N'; vacantes origen/destino=', @v1, N'/', @v2);
    SET @ok = IIF(@estado = 'APROBADA' AND @fin = @t_res AND @n1 = 1 AND @n2 = 1 AND @n3 = 1 AND @v1 = 2 AND @v2 = 1, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP09', N'Cambio viable aprobado por el gestor responsable', N'APROBADA; mismo curso; origen cerrado y destino vigente en el mismo instante; ocupación ajustada', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP10. Fallo técnico después de cerrar el origen: ROLLBACK
   Sin transacción externa: se usa la primera solicitud real pendiente y viable. Un trigger temporal lanza un error
   justo cuando el procedimiento inserta la inscripción de destino, es decir, después de haber cerrado el origen. */
SET @err = NULL; SET @msg = N'Sin error'; SET @ok = 0;
SELECT TOP (1) @id_sol = sc.id_solicitud_cambio, @id_ins = sc.id_inscripcion_seccion_origen, @gestor = sd.id_gestor_matricula
FROM dbo.solicitud_cambio sc
JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = io.id_detalle_matricula
WHERE sc.estado = 'PENDIENTE' AND sd.id_periodo_academico = 3 AND sd.estado = 'ABIERTA'
  AND dbo.fn_vacantes_seccion(sd.id_seccion) > 0
  AND NOT EXISTS (SELECT 1 FROM dbo.fn_cruces_horario(d.id_matricula, sd.id_seccion, d.id_detalle_matricula))
ORDER BY sc.id_solicitud_cambio;
DECLARE @sql NVARCHAR(600) = N'CREATE TRIGGER dbo.tr_prueba_fallo_tecnico ON dbo.inscripcion_seccion AFTER INSERT AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted WHERE id_solicitud_cambio = ' + CAST(@id_sol AS NVARCHAR(12)) + N')
        THROW 59999, N''Fallo técnico simulado después de cerrar el origen.'', 1;
END';
EXEC sys.sp_executesql @sql;
BEGIN TRY
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = @gestor, @decision = 'APROBAR',
         @fecha_operacion = @t_res, @estado_final = @estado OUTPUT;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
DROP TRIGGER IF EXISTS dbo.tr_prueba_fallo_tecnico;
SELECT @estado = estado FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol;
SELECT @fin = fecha_fin FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
SELECT @n1 = COUNT(*) FROM dbo.inscripcion_seccion WHERE id_solicitud_cambio = @id_sol;
SET @msg = CONCAT(N'solicitud ', @id_sol, N': error ', @err, N'; estado=', @estado, N'; origen vigente=', IIF(@fin IS NULL, N'sí', N'no'),
                  N'; inscripciones de destino=', @n1, N'; transacciones abiertas=', @@TRANCOUNT);
SET @ok = IIF(@err = 59999 AND @estado = 'PENDIENTE' AND @fin IS NULL AND @n1 = 0 AND @@TRANCOUNT = 0, 1, 0);
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP10', N'Fallo simulado tras cerrar el origen y antes de registrar el destino', N'ROLLBACK: origen vigente, solicitud PENDIENTE, ningún destino parcial', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP11. La misma solicitud no se resuelve dos veces */
SET @err = NULL; SET @msg = N'Sin error'; SET @n1 = NULL;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007,
         @motivo = N'Prueba: doble resolución.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = 1, @decision = 'APROBAR', @fecha_operacion = @t_res;
    SELECT @n1 = COUNT(*) FROM dbo.inscripcion_seccion WHERE id_solicitud_cambio = @id_sol;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = 1, @decision = 'APROBAR', @fecha_operacion = @t_res;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'inscripciones generadas tras la primera resolución=', @n1, N'; segunda resolución: Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP11', N'Aprobar por segunda vez una solicitud ya aprobada', N'1 sola inscripción nueva; segunda llamada con error 52204', @msg, IIF(@err = 52204 AND @n1 = 1, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP12. Publicar una sección incompleta */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_seccion_prueba 900008, @PRG101, 'ZP8', 20, 'SINCRONA', NULL, NULL, NULL, 0;     -- síncrona sin bloques
    UPDATE dbo.seccion SET estado = 'ABIERTA' WHERE id_seccion = 900008;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP12a', N'Abrir una sección SINCRONA sin bloques horarios', N'Error 53013', @msg, IIF(@err = 53013, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_seccion_prueba 900008, @PRG101, 'ZP8', 20, 'ASINCRONA', 3, '09:00', '11:00', 0;  -- asíncrona con un bloque
    UPDATE dbo.seccion SET estado = 'ABIERTA' WHERE id_seccion = 900008;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP12b', N'Abrir una sección ASINCRONA que tiene un bloque horario', N'Error 53013', @msg, IIF(@err = 53013, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.seccion (id_seccion, id_curso, id_periodo_academico, codigo, capacidad, tipo_dictado, id_gestor_matricula)
    VALUES (900008, @PRG101, 3, 'ZP8', 20, 'ASINCRONA', 1);                                       -- sin docente asignado
    UPDATE dbo.seccion SET estado = 'ABIERTA' WHERE id_seccion = 900008;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP12c', N'Abrir una sección sin docente asignado', N'Error 53013', @msg, IIF(@err = 53013, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP13. Reducir la capacidad por debajo de la ocupación */
SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @sec = s.id_seccion, @cap = s.capacidad, @n1 = s.capacidad - dbo.fn_vacantes_seccion(s.id_seccion)
FROM dbo.seccion s
WHERE s.id_periodo_academico = 3 AND s.estado = 'ABIERTA'
ORDER BY s.capacidad - dbo.fn_vacantes_seccion(s.id_seccion) DESC, s.id_seccion;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.seccion SET capacidad = @n1 - 1 WHERE id_seccion = @sec;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
SELECT @n2 = capacidad FROM dbo.seccion WHERE id_seccion = @sec;
SET @msg = CONCAT(N'sección ', @sec, N' con ', @n1, N' inscritos; capacidad sigue en ', @n2, N'. ', @msg);
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP13', N'Bajar la capacidad a menos de las inscripciones vigentes', N'Error 53011; capacidad sin cambio', @msg, IIF(@err = 53011 AND @n2 = @cap, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP14. Un estudiante no opera sobre la matrícula de otro */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_estudiante_prueba 900002;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900002, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007,
         @motivo = N'Prueba: inscripción ajena.', @fecha_operacion = @t_sol;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP14a', N'El estudiante B solicita cambiar una inscripción del estudiante A', N'Error 52104', @msg, IIF(@err = 52104, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_estudiante_prueba 900002;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007,
         @motivo = N'Prueba: cancelación ajena.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_cancelar_solicitud_cambio @id_estudiante = 900002, @id_solicitud_cambio = @id_sol, @fecha_operacion = @t_res;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP14b', N'El estudiante B cancela una solicitud del estudiante A', N'Error 52123', @msg, IIF(@err = 52123, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP15. Cancelar una solicitud que ya tiene estado final */
SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @id_sol = sc.id_solicitud_cambio, @est = m.id_estudiante
FROM dbo.solicitud_cambio sc
JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = io.id_detalle_matricula
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
WHERE m.id_periodo_academico = 3 AND sc.estado = 'APROBADA'
ORDER BY sc.id_solicitud_cambio;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_cancelar_solicitud_cambio @id_estudiante = @est, @id_solicitud_cambio = @id_sol, @fecha_operacion = '2026-08-21T09:00:00';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
SELECT @estado = estado FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol;
SET @msg = CONCAT(N'solicitud ', @id_sol, N' sigue ', @estado, N'. ', @msg);
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP15', N'El titular cancela una solicitud ya aprobada', N'Error 52124; estado final sin cambio', @msg, IIF(@err = 52124 AND @estado = 'APROBADA', 'SI', 'NO'));

/* ------------------------------------------------------------------ CP16. Aprobar o rechazar sin identificar al gestor */
SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @id_sol = id_solicitud_cambio FROM dbo.solicitud_cambio WHERE estado = 'PENDIENTE' ORDER BY id_solicitud_cambio;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.solicitud_cambio SET estado = 'APROBADA', fecha_resolucion = @t_res WHERE id_solicitud_cambio = @id_sol;   -- sin gestor
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP16a', N'UPDATE directo a APROBADA sin gestor', N'Error 547 (CHECK ck_solicitud_cambio_responsable_coherente)', LEFT(@msg, 500), IIF(@err = 547 AND @msg LIKE N'%responsable_coherente%', 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = NULL, @decision = 'APROBAR', @fecha_operacion = @t_res;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP16b', N'Resolver con el procedimiento sin indicar gestor', N'Error 52206', @msg, IIF(@err = 52206, 'SI', 'NO'));

/* ------------------------------------------------------------------ CP17. Quien resuelve debe ser un gestor responsable */
SET @err = NULL; SET @msg = N'Sin error';
SELECT @est = m.id_estudiante
FROM dbo.solicitud_cambio sc
JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = io.id_detalle_matricula
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
WHERE sc.id_solicitud_cambio = @id_sol;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = @est, @decision = 'APROBAR', @fecha_operacion = @t_res;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP17a', N'El propio estudiante intenta aprobar su solicitud (su id no es de un gestor)', N'Error 52206', @msg, IIF(@err = 52206, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @gestor = g.id_gestor_matricula
FROM dbo.gestor_matricula g
WHERE g.id_gestor_matricula NOT IN (
        SELECT so.id_gestor_matricula FROM dbo.solicitud_cambio sc JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
        JOIN dbo.seccion so ON so.id_seccion = io.id_seccion WHERE sc.id_solicitud_cambio = @id_sol
        UNION
        SELECT sd.id_gestor_matricula FROM dbo.solicitud_cambio sc JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino WHERE sc.id_solicitud_cambio = @id_sol)
ORDER BY g.id_gestor_matricula;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = @gestor, @decision = 'APROBAR', @fecha_operacion = @t_res;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('CP17b', N'Un gestor que no responde por ninguna de las dos secciones intenta resolver', N'Error 52207', @msg, IIF(@err = 52207, 'SI', 'NO'));

/* ================================================================== CASOS COMPLEMENTARIOS */

/* X01. Fuera de la ventana de matrícula */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = '2026-08-25T10:00:00';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X01', N'Matricular después del cierre de la ventana (25 de agosto)', N'Error 52004', @msg, IIF(@err = 52004, 'SI', 'NO'));

/* X02. Límite de créditos del periodo (22.0) */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #aprobar_curso_prueba 900001, @PRG101;
    EXEC #aprobar_curso_prueba 900001, @MAT101;
    EXEC #aprobar_curso_prueba 900001, @COM101;
    EXEC #aprobar_curso_prueba 900001, @PRG102;
    EXEC #aprobar_curso_prueba 900001, @MAT102;
    EXEC #crear_seccion_prueba 900011, @MAT103, 'ZP1', 5, 'ASINCRONA';
    EXEC #crear_seccion_prueba 900012, @BDD201, 'ZP1', 5, 'ASINCRONA';
    EXEC #crear_seccion_prueba 900013, @SWE201, 'ZP1', 5, 'ASINCRONA';
    EXEC #crear_seccion_prueba 900014, @EST201, 'ZP1', 5, 'ASINCRONA';
    EXEC #crear_seccion_prueba 900015, @FIS101, 'ZP1', 5, 'ASINCRONA';
    EXEC #crear_seccion_prueba 900016, @COM102, 'ZP1', 5, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900011, @id_plan_estudio = 2, @fecha_operacion = @t_mat;   --  4.0
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900012, @fecha_operacion = @t_mat;                          --  8.0
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900013, @fecha_operacion = @t_mat;                          -- 12.0
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900014, @fecha_operacion = @t_mat;                          -- 16.0
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900015, @fecha_operacion = @t_mat;                          -- 20.0
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900016, @fecha_operacion = @t_mat;                          -- 23.0 > 22.0
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X02', N'Sexto curso que lleva la matrícula de 20.0 a 23.0 créditos (límite 22.0)', N'Error 52012', @msg, IIF(@err = 52012, 'SI', 'NO'));

/* X03. Curso que no pertenece al plan de la matrícula */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @CCO101, 'ZP1', 2, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X03', N'Matricular CCO101 con el plan ISW-2026, que no lo incluye', N'Error 52008', @msg, IIF(@err = 52008, 'SI', 'NO'));

/* X04. Curso ya aprobado */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #aprobar_curso_prueba 900001, @PRG101;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X04', N'Matricular un curso que el estudiante ya aprobó', N'Error 52010', @msg, IIF(@err = 52010, 'SI', 'NO'));

/* X05. Sección que no está abierta */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'ASINCRONA', NULL, NULL, NULL, 0;       -- se queda en BORRADOR
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X05a', N'Matricular en una sección en BORRADOR', N'Error 52003', @msg, IIF(@err = 52003, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @sec = id_seccion FROM dbo.seccion WHERE id_periodo_academico = 3 AND estado = 'CERRADA' ORDER BY id_seccion;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    INSERT INTO dbo.matricula (id_matricula, id_estudiante, id_periodo_academico, id_plan_estudio, fecha_registro) VALUES (900001, 900001, 3, 2, @t_mat);
    INSERT INTO dbo.detalle_matricula (id_detalle_matricula, id_matricula, id_curso, fecha_registro)
    SELECT 900001, 900001, id_curso, @t_mat FROM dbo.seccion WHERE id_seccion = @sec;
    INSERT INTO dbo.inscripcion_seccion (id_inscripcion_seccion, id_detalle_matricula, id_seccion, id_solicitud_cambio, fecha_inicio, fecha_fin)
    VALUES (900001, 900001, @sec, NULL, @t_mat, NULL);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X05b', N'INSERT directo de una inscripción en una sección CERRADA', N'Error 53001 (trigger de cupo)', @msg, IIF(@err = 53001, 'SI', 'NO'));

/* X06. Dos solicitudes pendientes sobre la misma inscripción */
SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007, @motivo = N'Prueba: primera solicitud.', @fecha_operacion = @t_sol;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007, @motivo = N'Prueba: segunda solicitud.', @fecha_operacion = @t_sol;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X06', N'Segunda solicitud mientras la primera sigue pendiente', N'Error 52111', @msg, IIF(@err = 52111, 'SI', 'NO'));

/* X07. Aprobar cuando el destino ya no tiene vacantes: rechazo de negocio, sin cambio de inscripción */
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_estudiante_prueba 900002;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900003, @PRG101, 'ZP3', 1, 'ASINCRONA';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900003,
         @motivo = N'Prueba: destino que se llena.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900002, @id_seccion = 900003, @id_plan_estudio = 2, @fecha_operacion = @t_sol;   -- otro estudiante ocupa la vacante
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = 1, @decision = 'APROBAR',
         @fecha_operacion = @t_res, @estado_final = @estado OUTPUT;
    SELECT @motivo = motivo_resolucion FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol;
    SELECT @fin = fecha_fin FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
    SELECT @n1 = COUNT(*) FROM dbo.inscripcion_seccion WHERE id_solicitud_cambio = @id_sol;
    SET @msg = CONCAT(N'estado=', @estado, N'; motivo="', @motivo, N'"; origen vigente=', IIF(@fin IS NULL, N'sí', N'no'), N'; inscripciones nuevas=', @n1);
    SET @ok = IIF(@estado = 'RECHAZADA' AND @motivo LIKE N'%vacantes%' AND @fin IS NULL AND @n1 = 0, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X07', N'Aprobar cuando otro estudiante ocupó la última vacante del destino', N'RECHAZADA con motivo de vacantes; inscripción original intacta', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* X08. Aprobar cuando el destino se cruza con otro curso del estudiante */
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900005, @MAT101, 'ZP5', 2, 'SINCRONA', 1, '20:00', '22:00';
    EXEC #crear_seccion_prueba 900009, @PRG101, 'ZP9', 2, 'SINCRONA', 1, '21:00', '23:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900005, @fecha_operacion = @t_mat;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900009,
         @motivo = N'Prueba: destino con cruce.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = 1, @decision = 'APROBAR',
         @fecha_operacion = @t_res, @estado_final = @estado OUTPUT;
    SELECT @motivo = motivo_resolucion FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol;
    SELECT @fin = fecha_fin FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
    SET @msg = CONCAT(N'estado=', @estado, N'; motivo="', @motivo, N'"; origen vigente=', IIF(@fin IS NULL, N'sí', N'no'));
    SET @ok = IIF(@estado = 'RECHAZADA' AND @motivo LIKE N'%MAT101 ZP5 (lunes 20:00-22:00)%' AND @fin IS NULL, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X08', N'Aprobar un destino (lunes 21:00-23:00) que se cruza con MAT101 (lunes 20:00-22:00)', N'RECHAZADA con motivo de cruce; el curso que se mueve no cuenta como cruce', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* X09. Rechazo: exige motivo y deja la inscripción intacta */
SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @id_sol = sc.id_solicitud_cambio, @gestor = sd.id_gestor_matricula, @id_ins = sc.id_inscripcion_seccion_origen
FROM dbo.solicitud_cambio sc JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
WHERE sc.estado = 'PENDIENTE' ORDER BY sc.id_solicitud_cambio;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = @gestor, @decision = 'RECHAZAR', @motivo_resolucion = N'   ', @fecha_operacion = @t_res;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X09a', N'Rechazar con el motivo en blanco', N'Error 52202', @msg, IIF(@err = 52202, 'SI', 'NO'));

SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = @gestor, @decision = 'RECHAZAR',
         @motivo_resolucion = N'Prueba: el motivo no sustenta el cambio.', @fecha_operacion = @t_res, @estado_final = @estado OUTPUT;
    SELECT @n1 = COUNT(*) FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol AND estado = 'RECHAZADA' AND id_gestor_matricula = @gestor AND fecha_resolucion = @t_res;
    SELECT @fin = fecha_fin FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
    SET @msg = CONCAT(N'estado=', @estado, N'; rechazo con gestor y fecha=', @n1, N'; origen vigente=', IIF(@fin IS NULL, N'sí', N'no'));
    SET @ok = IIF(@estado = 'RECHAZADA' AND @n1 = 1 AND @fin IS NULL, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X09b', N'Rechazo con motivo por el gestor responsable', N'RECHAZADA con gestor, fecha y motivo; inscripción intacta', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* X10. El historial no se borra ni se reescribe */
SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @id_ins = i.id_inscripcion_seccion FROM dbo.inscripcion_seccion i
WHERE NOT EXISTS (SELECT 1 FROM dbo.solicitud_cambio sc WHERE sc.id_inscripcion_seccion_origen = i.id_inscripcion_seccion)
ORDER BY i.id_inscripcion_seccion;
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X10a', N'DELETE de una inscripción', N'Error 53003 (trigger de historial)', @msg, IIF(@err = 53003, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @id_ins = id_inscripcion_seccion FROM dbo.inscripcion_seccion WHERE fecha_fin IS NOT NULL ORDER BY id_inscripcion_seccion;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.inscripcion_seccion SET fecha_fin = DATEADD(DAY, 1, fecha_fin) WHERE id_inscripcion_seccion = @id_ins;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X10b', N'UPDATE de una inscripción histórica (ya cerrada)', N'Error 53005 (trigger de historial)', @msg, IIF(@err = 53005, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
SELECT TOP (1) @id_sol = id_solicitud_cambio FROM dbo.solicitud_cambio WHERE estado = 'RECHAZADA' ORDER BY id_solicitud_cambio;
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X10c', N'DELETE de una solicitud rechazada', N'Error 53006 (trigger de resolución)', @msg, IIF(@err = 53006, 'SI', 'NO'));

SET @err = NULL; SET @msg = N'Sin error';
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.solicitud_cambio SET motivo_resolucion = N'Texto reescrito después de resolver.' WHERE id_solicitud_cambio = @id_sol;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @err = ERROR_NUMBER(); SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X10d', N'UPDATE de una solicitud que ya tiene estado final', N'Error 53008 (trigger de resolución)', @msg, IIF(@err = 53008, 'SI', 'NO'));

/* X11. Cancelación válida por el titular */
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007,
         @motivo = N'Prueba: cancelación.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_cancelar_solicitud_cambio @id_estudiante = 900001, @id_solicitud_cambio = @id_sol, @fecha_operacion = @t_res;
    SELECT @n1 = COUNT(*) FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_sol AND estado = 'CANCELADA' AND id_gestor_matricula IS NULL AND fecha_resolucion = @t_res;
    SELECT @fin = fecha_fin FROM dbo.inscripcion_seccion WHERE id_inscripcion_seccion = @id_ins;
    SET @msg = CONCAT(N'cancelada sin gestor y con fecha=', @n1, N'; origen vigente=', IIF(@fin IS NULL, N'sí', N'no'));
    SET @ok = IIF(@n1 = 1 AND @fin IS NULL, 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X11', N'El titular cancela su solicitud pendiente', N'CANCELADA, sin gestor, con fecha; inscripción intacta', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* X12. Dos solicitudes pendientes del mismo estudiante: el reporte con cursor (S09) y la aprobación real coinciden.
   La primera mueve PRG101 al martes 18:00-20:00; la segunda quiere MAT101 el martes 19:00-21:00. El destino de la
   segunda no se cruza con el horario vigente (lunes y miércoles), pero sí con el que deja la primera. */
DECLARE @diag TABLE (orden INT, id_solicitud_cambio INT, fecha_solicitud DATETIME, curso VARCHAR(20), seccion_origen VARCHAR(20),
                     seccion_destino VARCHAR(20), vacantes_destino INT, diagnostico VARCHAR(20), detalle NVARCHAR(250));
DECLARE @d1 VARCHAR(20), @d2 VARCHAR(20), @det2 NVARCHAR(250), @estado2 VARCHAR(10),
        @t_sol2 DATETIME = DATEADD(MINUTE, 1, @t_sol), @t_res2 DATETIME = DATEADD(MINUTE, 1, @t_res);
SET @msg = NULL; SET @ok = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC #crear_estudiante_prueba 900001;
    EXEC #crear_seccion_prueba 900001, @PRG101, 'ZP1', 2, 'SINCRONA', 1, '18:00', '20:00';   -- PRG101, origen: lunes
    EXEC #crear_seccion_prueba 900007, @PRG101, 'ZP7', 2, 'SINCRONA', 2, '18:00', '20:00';   -- PRG101, destino: martes 18-20
    EXEC #crear_seccion_prueba 900005, @MAT101, 'ZP5', 2, 'SINCRONA', 3, '18:00', '20:00';   -- MAT101, origen: miércoles
    EXEC #crear_seccion_prueba 900009, @MAT101, 'ZP9', 2, 'SINCRONA', 2, '19:00', '21:00';   -- MAT101, destino: martes 19-21
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001, @id_plan_estudio = 2, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins OUTPUT;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900005, @fecha_operacion = @t_mat, @id_inscripcion_seccion = @id_ins2 OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins, @id_seccion_destino = 900007,
         @motivo = N'Prueba: primer cambio del estudiante.', @fecha_operacion = @t_sol, @id_solicitud_cambio = @id_sol OUTPUT;
    EXEC dbo.usp_solicitar_cambio_seccion @id_estudiante = 900001, @id_inscripcion_seccion_origen = @id_ins2, @id_seccion_destino = 900009,
         @motivo = N'Prueba: segundo cambio del mismo estudiante.', @fecha_operacion = @t_sol2, @id_solicitud_cambio = @id_nueva OUTPUT;
    -- 1) Lo que anticipa el reporte, sin resolver nada.
    INSERT INTO @diag
        EXEC dbo.usp_reporte_solicitudes_pendientes @codigo_periodo = '2026-20', @fecha_referencia = @t_res, @solo_detalle = 1;
    SELECT @d1 = diagnostico FROM @diag WHERE id_solicitud_cambio = @id_sol;
    SELECT @d2 = diagnostico, @det2 = detalle FROM @diag WHERE id_solicitud_cambio = @id_nueva;
    -- 2) Lo que ocurre al aprobar las dos en el mismo orden.
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_sol, @id_gestor_matricula = 1, @decision = 'APROBAR',
         @fecha_operacion = @t_res, @estado_final = @estado OUTPUT;
    EXEC dbo.usp_resolver_solicitud_cambio @id_solicitud_cambio = @id_nueva, @id_gestor_matricula = 1, @decision = 'APROBAR',
         @fecha_operacion = @t_res2, @estado_final = @estado2 OUTPUT;
    SELECT @motivo = motivo_resolucion FROM dbo.solicitud_cambio WHERE id_solicitud_cambio = @id_nueva;
    SET @msg = CONCAT(N'reporte: 1.ª=', @d1, N'; 2.ª=', @d2, N' ("', @det2, N'"); aprobación real: 1.ª=', @estado, N'; 2.ª=', @estado2);
    SET @ok = IIF(@d1 = 'VIABLE' AND @d2 = 'CRUCE_DE_HORARIO' AND @det2 LIKE N'%PRG101 ZP7 (martes 18:00-20:00)%'
                  AND @estado = 'APROBADA' AND @estado2 = 'RECHAZADA' AND @motivo LIKE N'%PRG101 ZP7 (martes 18:00-20:00)%', 1, 0);
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @msg = CONCAT(N'Error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH
INSERT INTO @resultado (caso, descripcion, esperado, obtenido, conforme)
VALUES ('X12', N'Dos solicitudes pendientes del mismo estudiante; la segunda se cruza con el destino de la primera',
        N'Reporte: VIABLE y CRUCE_DE_HORARIO; aprobación real: APROBADA y RECHAZADA', @msg, IIF(@ok = 1, 'SI', 'NO'));

/* ================================================================== RESULTADOS */
SELECT CONVERT(VARCHAR(19), SYSDATETIME(), 120) AS fecha_ejecucion, @@SERVERNAME AS servidor, DB_NAME() AS base_de_datos,
       SUSER_SNAME() AS inicio_de_sesion, CAST(SERVERPROPERTY('ProductVersion') AS VARCHAR(20)) AS version_motor;

SELECT caso, descripcion, esperado, obtenido, conforme FROM @resultado ORDER BY orden;

SELECT COUNT(*) AS casos_ejecutados,
       SUM(CASE WHEN conforme = 'SI' THEN 1 ELSE 0 END) AS conformes,
       SUM(CASE WHEN conforme = 'NO' THEN 1 ELSE 0 END) AS no_conformes
FROM @resultado;

-- La base debe quedar como estaba: sin datos de prueba ni trigger temporal.
SELECT (SELECT COUNT(*) FROM dbo.estudiante WHERE id_estudiante >= 900000) AS estudiantes_de_prueba,
       (SELECT COUNT(*) FROM dbo.seccion WHERE id_seccion >= 900000) AS secciones_de_prueba,
       (SELECT COUNT(*) FROM dbo.matricula) AS matriculas,
       (SELECT COUNT(*) FROM dbo.inscripcion_seccion) AS inscripciones,
       (SELECT COUNT(*) FROM dbo.solicitud_cambio WHERE estado = 'PENDIENTE') AS solicitudes_pendientes,
       (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1) AS triggers_en_tablas,
       @@TRANCOUNT AS transacciones_abiertas;
GO
-- Las transacciones revertidas no devuelven los números de las secuencias: se dejan otra vez en máximo + 1.
EXEC dbo.usp_sincronizar_secuencias;
PRINT N'PRUEBAS_TERMINADAS';
GO
