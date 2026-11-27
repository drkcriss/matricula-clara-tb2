-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 05: objetos programables de MatriculaClara_TB2_Dev.
--   A. Secuencias .............. generan los identificadores que el esquema recibe de forma explícita.
--   B. Funciones ............... vacantes, créditos, horario, cruces y prerrequisitos pendientes.
--   C. Procedimientos .......... T01 matricular, T02 solicitar y cancelar, T03 resolver (sección 4.2.1.3 del informe).
--   D. Reportes ................ ocupación (HAVING + subconsultas) y solicitudes pendientes (cursor + IF/ELSE).
--   E. Triggers de control ..... cupo, historial, resolución, oferta y prerrequisitos.
-- Se ejecuta después de cargar los datos (script 03): los triggers controlan las operaciones nuevas.
-- No crea ni modifica tablas ni columnas; el esquema sigue siendo el de 17 tablas verificado por el script 02.
-- Errores de negocio: 52001-52099 matrícula, 52101-52199 solicitud, 52201-52299 resolución,
--                     52301-52399 reportes, 53001-53099 triggers.
USE MatriculaClara_TB2_Dev;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =====================================================================================
   A. SECUENCIAS
   El TB1 definió claves primarias int sin autoincremento: el valor se entrega al insertar.
   Una secuencia entrega ese valor sin repetirlo aunque dos sesiones lo pidan a la vez.
   ===================================================================================== */
IF OBJECT_ID(N'dbo.seq_matricula', N'SO') IS NULL
    CREATE SEQUENCE dbo.seq_matricula AS INT START WITH 1 INCREMENT BY 1 NO CACHE;
IF OBJECT_ID(N'dbo.seq_detalle_matricula', N'SO') IS NULL
    CREATE SEQUENCE dbo.seq_detalle_matricula AS INT START WITH 1 INCREMENT BY 1 NO CACHE;
IF OBJECT_ID(N'dbo.seq_inscripcion_seccion', N'SO') IS NULL
    CREATE SEQUENCE dbo.seq_inscripcion_seccion AS INT START WITH 1 INCREMENT BY 1 NO CACHE;
IF OBJECT_ID(N'dbo.seq_solicitud_cambio', N'SO') IS NULL
    CREATE SEQUENCE dbo.seq_solicitud_cambio AS INT START WITH 1 INCREMENT BY 1 NO CACHE;
GO

-- Deja cada secuencia en el máximo actual + 1. Se ejecuta tras la carga y antes de una demostración,
-- porque una transacción revertida no devuelve los números que pidió.
CREATE OR ALTER PROCEDURE dbo.usp_sincronizar_secuencias
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @siguiente INT, @sql NVARCHAR(200);

    SELECT @siguiente = ISNULL(MAX(id_matricula), 0) + 1 FROM dbo.matricula;
    SET @sql = N'ALTER SEQUENCE dbo.seq_matricula RESTART WITH ' + CAST(@siguiente AS NVARCHAR(12)) + N';';
    EXEC sys.sp_executesql @sql;

    SELECT @siguiente = ISNULL(MAX(id_detalle_matricula), 0) + 1 FROM dbo.detalle_matricula;
    SET @sql = N'ALTER SEQUENCE dbo.seq_detalle_matricula RESTART WITH ' + CAST(@siguiente AS NVARCHAR(12)) + N';';
    EXEC sys.sp_executesql @sql;

    SELECT @siguiente = ISNULL(MAX(id_inscripcion_seccion), 0) + 1 FROM dbo.inscripcion_seccion;
    SET @sql = N'ALTER SEQUENCE dbo.seq_inscripcion_seccion RESTART WITH ' + CAST(@siguiente AS NVARCHAR(12)) + N';';
    EXEC sys.sp_executesql @sql;

    SELECT @siguiente = ISNULL(MAX(id_solicitud_cambio), 0) + 1 FROM dbo.solicitud_cambio;
    SET @sql = N'ALTER SEQUENCE dbo.seq_solicitud_cambio RESTART WITH ' + CAST(@siguiente AS NVARCHAR(12)) + N';';
    EXEC sys.sp_executesql @sql;
END
GO

/* =====================================================================================
   B. FUNCIONES
   ===================================================================================== */

-- Fecha y hora actuales de Lima (America/Lima no usa horario de verano).
CREATE OR ALTER FUNCTION dbo.fn_ahora_lima ()
RETURNS DATETIME
AS
BEGIN
    RETURN CAST(SYSDATETIMEOFFSET() AT TIME ZONE 'SA Pacific Standard Time' AS DATETIME);
END
GO

-- Vacantes de una sección: capacidad menos inscripciones vigentes. No se guarda un contador (RN05).
CREATE OR ALTER FUNCTION dbo.fn_vacantes_seccion (@id_seccion INT)
RETURNS INT
AS
BEGIN
    RETURN (SELECT s.capacidad - (SELECT COUNT(*)
                                  FROM dbo.inscripcion_seccion i
                                  WHERE i.id_seccion = s.id_seccion AND i.fecha_fin IS NULL)
            FROM dbo.seccion s
            WHERE s.id_seccion = @id_seccion);
END
GO

-- Créditos de una matrícula: suma de los créditos de sus cursos. El total no se guarda (RN07).
CREATE OR ALTER FUNCTION dbo.fn_creditos_matricula (@id_matricula INT)
RETURNS DECIMAL(6,1)
AS
BEGIN
    RETURN (SELECT ISNULL(SUM(c.creditos), 0)
            FROM dbo.detalle_matricula d
            JOIN dbo.curso c ON c.id_curso = d.id_curso
            WHERE d.id_matricula = @id_matricula);
END
GO

-- Horario vigente de un estudiante en un periodo: un bloque por fila.
CREATE OR ALTER FUNCTION dbo.fn_horario_estudiante (@codigo_estudiante VARCHAR(20), @codigo_periodo VARCHAR(20))
RETURNS TABLE
AS
RETURN (
    SELECT b.dia_semana,
           CHOOSE(b.dia_semana, N'lunes', N'martes', N'miércoles', N'jueves', N'viernes', N'sábado', N'domingo') AS dia,
           b.hora_inicio, b.hora_fin,
           c.codigo AS curso, c.nombre AS nombre_curso, s.codigo AS seccion, s.tipo_dictado
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.fecha_fin IS NULL
    JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.bloque_horario b ON b.id_seccion = s.id_seccion
    WHERE e.codigo = @codigo_estudiante AND p.codigo = @codigo_periodo
);
GO

-- Bloques vigentes de una matrícula que se superponen con los de una sección candidata (RN06).
-- Dos bloques se cruzan si son del mismo día y cada uno empieza antes de que termine el otro;
-- si uno termina justo cuando empieza el otro, son compatibles.
-- @id_detalle_excluido: en un cambio se ignora el curso que se está moviendo.
CREATE OR ALTER FUNCTION dbo.fn_cruces_horario (@id_matricula INT, @id_seccion_candidata INT, @id_detalle_excluido INT)
RETURNS TABLE
AS
RETURN (
    SELECT c.codigo AS curso, s.codigo AS seccion, bv.dia_semana, bv.hora_inicio, bv.hora_fin,
           c.codigo + N' ' + s.codigo + N' ('
             + CHOOSE(bv.dia_semana, N'lunes', N'martes', N'miércoles', N'jueves', N'viernes', N'sábado', N'domingo')
             + N' ' + CONVERT(NCHAR(5), bv.hora_inicio, 108) + N'-' + CONVERT(NCHAR(5), bv.hora_fin, 108) + N')' AS descripcion
    FROM dbo.detalle_matricula d
    JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.fecha_fin IS NULL
    JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.bloque_horario bv ON bv.id_seccion = i.id_seccion
    JOIN dbo.bloque_horario bn ON bn.id_seccion = @id_seccion_candidata
                              AND bn.dia_semana = bv.dia_semana
                              AND bn.hora_inicio < bv.hora_fin
                              AND bv.hora_inicio < bn.hora_fin
    WHERE d.id_matricula = @id_matricula
      AND (@id_detalle_excluido IS NULL OR d.id_detalle_matricula <> @id_detalle_excluido)
);
GO

-- Prerrequisitos directos de un curso, según el plan, que el estudiante aún no tiene aprobados (RN04).
CREATE OR ALTER FUNCTION dbo.fn_prerrequisitos_pendientes (@id_estudiante INT, @id_plan_estudio INT, @id_curso INT, @inicio_clases DATE)
RETURNS TABLE
AS
RETURN (
    SELECT cr.id_curso, cr.codigo, cr.nombre
    FROM dbo.curso_plan cpo
    JOIN dbo.prerrequisito pr ON pr.id_curso_plan_objetivo = cpo.id_curso_plan
    JOIN dbo.curso_plan cpr ON cpr.id_curso_plan = pr.id_curso_plan_requerido
    JOIN dbo.curso cr ON cr.id_curso = cpr.id_curso
    WHERE cpo.id_plan_estudio = @id_plan_estudio
      AND cpo.id_curso = @id_curso
      AND NOT EXISTS (SELECT 1
                      FROM dbo.antecedente_academico a
                      WHERE a.id_estudiante = @id_estudiante
                        AND a.id_curso = cpr.id_curso
                        AND a.fecha_aprobacion < @inicio_clases)
);
GO

/* =====================================================================================
   C. PROCEDIMIENTOS TRANSACCIONALES
   Criterio de protección común (sección 4.2.1.3): cada operación bloquea primero la fila
   del estudiante y después la fila de cada sección implicada, en orden ascendente de id.
   Al usar siempre el mismo orden, dos operaciones no se esperan mutuamente.
   ===================================================================================== */

-- T01. Confirmar matrícula o agregar un curso.
-- Crea la cabecera si el estudiante aún no tiene matrícula en el periodo, el curso y su inscripción inicial.
CREATE OR ALTER PROCEDURE dbo.usp_matricular_curso
    @id_estudiante          INT,
    @id_seccion             INT,
    @id_plan_estudio        INT      = NULL,          -- obligatorio solo al crear la cabecera
    @fecha_operacion        DATETIME = NULL,          -- NULL = hora actual de Lima; en las pruebas se indica
    @id_matricula           INT      = NULL OUTPUT,
    @id_detalle_matricula   INT      = NULL OUTPUT,
    @id_inscripcion_seccion INT      = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @existe INT, @id_curso INT, @id_periodo INT, @capacidad SMALLINT, @estado VARCHAR(10),
            @inicio_matricula DATETIME, @fin_matricula DATETIME, @inicio_clases DATE, @limite DECIMAL(4,1),
            @plan_matricula INT, @creditos_curso DECIMAL(4,1), @creditos_actuales DECIMAL(6,1),
            @vigentes INT, @faltantes NVARCHAR(400), @cruce NVARCHAR(200), @mensaje NVARCHAR(700);

    SET @id_matricula = NULL;
    SET @id_detalle_matricula = NULL;
    SET @id_inscripcion_seccion = NULL;

    BEGIN TRY
        IF @fecha_operacion IS NULL SET @fecha_operacion = dbo.fn_ahora_lima();

        BEGIN TRANSACTION;

        -- 1. Protección del estudiante: sus operaciones simultáneas avanzan de una en una.
        SELECT @existe = id_estudiante
        FROM dbo.estudiante WITH (UPDLOCK, HOLDLOCK)
        WHERE id_estudiante = @id_estudiante;
        IF @existe IS NULL THROW 52001, N'El estudiante indicado no existe.', 1;

        -- 2. Protección de la sección: dos estudiantes no toman a la vez la última vacante.
        SELECT @id_curso = id_curso, @id_periodo = id_periodo_academico, @capacidad = capacidad, @estado = estado
        FROM dbo.seccion WITH (UPDLOCK, HOLDLOCK)
        WHERE id_seccion = @id_seccion;
        IF @id_curso IS NULL THROW 52002, N'La sección indicada no existe.', 1;
        IF @estado <> 'ABIERTA' THROW 52003, N'La sección no está abierta para matrícula.', 1;

        -- 3. Ventana de matrícula (el extremo final no se incluye).
        SELECT @inicio_matricula = inicio_matricula, @fin_matricula = fin_matricula,
               @inicio_clases = fecha_inicio_clases, @limite = limite_creditos
        FROM dbo.periodo_academico
        WHERE id_periodo_academico = @id_periodo;
        IF @fecha_operacion < @inicio_matricula OR @fecha_operacion >= @fin_matricula
            THROW 52004, N'La operación está fuera de la ventana de matrícula del periodo.', 1;

        -- 4. Cabecera: se reutiliza la del periodo si ya existe (RN02).
        SELECT @id_matricula = id_matricula, @plan_matricula = id_plan_estudio
        FROM dbo.matricula
        WHERE id_estudiante = @id_estudiante AND id_periodo_academico = @id_periodo;

        IF @id_matricula IS NULL
        BEGIN
            IF @id_plan_estudio IS NULL
                THROW 52005, N'Falta indicar el plan de estudios para crear la matrícula del periodo.', 1;
            IF NOT EXISTS (SELECT 1 FROM dbo.plan_estudio
                           WHERE id_plan_estudio = @id_plan_estudio AND fecha_vigencia <= @inicio_clases)
                THROW 52006, N'El plan de estudios no existe o aún no está vigente para el periodo.', 1;
            SET @plan_matricula = @id_plan_estudio;
        END
        ELSE IF @id_plan_estudio IS NOT NULL AND @id_plan_estudio <> @plan_matricula
            THROW 52007, N'La matrícula del periodo ya usa otro plan de estudios.', 1;

        -- 5. Curso del plan, sin repetir y no aprobado antes (RN02, RN03, RN04).
        IF NOT EXISTS (SELECT 1 FROM dbo.curso_plan WHERE id_plan_estudio = @plan_matricula AND id_curso = @id_curso)
            THROW 52008, N'El curso de la sección no pertenece al plan de estudios de la matrícula.', 1;
        IF @id_matricula IS NOT NULL
           AND EXISTS (SELECT 1 FROM dbo.detalle_matricula WHERE id_matricula = @id_matricula AND id_curso = @id_curso)
            THROW 52009, N'El curso ya está en la matrícula del periodo.', 1;
        IF EXISTS (SELECT 1 FROM dbo.antecedente_academico WHERE id_estudiante = @id_estudiante AND id_curso = @id_curso)
            THROW 52010, N'El estudiante ya aprobó este curso.', 1;

        -- 6. Prerrequisitos: se indica cuáles faltan (RN04).
        SELECT @faltantes = STRING_AGG(codigo, ', ') WITHIN GROUP (ORDER BY codigo)
        FROM dbo.fn_prerrequisitos_pendientes(@id_estudiante, @plan_matricula, @id_curso, @inicio_clases);
        IF @faltantes IS NOT NULL
        BEGIN
            SET @mensaje = N'Faltan prerrequisitos por aprobar: ' + @faltantes + N'.';
            THROW 52011, @mensaje, 1;
        END

        -- 7. Créditos: se calculan desde los cursos; cada curso cuenta una vez (RN07).
        SELECT @creditos_curso = creditos FROM dbo.curso WHERE id_curso = @id_curso;
        SET @creditos_actuales = CASE WHEN @id_matricula IS NULL THEN 0 ELSE dbo.fn_creditos_matricula(@id_matricula) END;
        IF @creditos_actuales + @creditos_curso > @limite
        BEGIN
            SET @mensaje = N'El curso supera el límite de créditos del periodo: '
                         + CAST(@creditos_actuales AS NVARCHAR(10)) + N' matriculados + '
                         + CAST(@creditos_curso AS NVARCHAR(10)) + N' del curso > '
                         + CAST(@limite AS NVARCHAR(10)) + N'.';
            THROW 52012, @mensaje, 1;
        END

        -- 8. Cupo: se vuelve a contar dentro de la transacción; ver una vacante no la reserva (RN05).
        SELECT @vigentes = COUNT(*)
        FROM dbo.inscripcion_seccion
        WHERE id_seccion = @id_seccion AND fecha_fin IS NULL;
        IF @vigentes >= @capacidad THROW 52013, N'La sección ya no tiene vacantes.', 1;

        -- 9. Cruce de horarios con las secciones vigentes del estudiante (RN06).
        IF @id_matricula IS NOT NULL
        BEGIN
            SELECT TOP (1) @cruce = descripcion
            FROM dbo.fn_cruces_horario(@id_matricula, @id_seccion, NULL)
            ORDER BY dia_semana, hora_inicio;
            IF @cruce IS NOT NULL
            BEGIN
                SET @mensaje = N'La sección se cruza con ' + @cruce + N'.';
                THROW 52014, @mensaje, 1;
            END
        END

        -- 10. Escritura: cabecera (si es nueva), curso e inscripción inicial, todo o nada.
        IF @id_matricula IS NULL
        BEGIN
            SET @id_matricula = NEXT VALUE FOR dbo.seq_matricula;
            INSERT INTO dbo.matricula (id_matricula, id_estudiante, id_periodo_academico, id_plan_estudio, fecha_registro)
            VALUES (@id_matricula, @id_estudiante, @id_periodo, @plan_matricula, @fecha_operacion);
        END

        SET @id_detalle_matricula = NEXT VALUE FOR dbo.seq_detalle_matricula;
        INSERT INTO dbo.detalle_matricula (id_detalle_matricula, id_matricula, id_curso, fecha_registro)
        VALUES (@id_detalle_matricula, @id_matricula, @id_curso, @fecha_operacion);

        SET @id_inscripcion_seccion = NEXT VALUE FOR dbo.seq_inscripcion_seccion;
        INSERT INTO dbo.inscripcion_seccion (id_inscripcion_seccion, id_detalle_matricula, id_seccion, id_solicitud_cambio, fecha_inicio, fecha_fin)
        VALUES (@id_inscripcion_seccion, @id_detalle_matricula, @id_seccion, NULL, @fecha_operacion, NULL);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;   -- no queda una cabecera vacía ni un curso sin sección
        THROW;
    END CATCH
END
GO

-- T02 (crear). Registrar una solicitud de cambio. No reserva vacante ni cierra el origen.
CREATE OR ALTER PROCEDURE dbo.usp_solicitar_cambio_seccion
    @id_estudiante                 INT,
    @id_inscripcion_seccion_origen INT,
    @id_seccion_destino            INT,
    @motivo                        NVARCHAR(500),
    @fecha_operacion               DATETIME = NULL,
    @id_solicitud_cambio           INT      = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @existe INT, @titular INT, @fin_origen DATETIME, @inicio_origen DATETIME, @seccion_origen INT,
            @curso_origen INT, @periodo_origen INT, @curso_destino INT, @periodo_destino INT,
            @estado_destino VARCHAR(10), @inicio_cambio DATETIME, @fin_cambio DATETIME;

    SET @id_solicitud_cambio = NULL;

    BEGIN TRY
        IF @fecha_operacion IS NULL SET @fecha_operacion = dbo.fn_ahora_lima();
        IF @motivo IS NULL OR LEN(LTRIM(RTRIM(@motivo))) = 0
            THROW 52101, N'El motivo de la solicitud es obligatorio.', 1;

        BEGIN TRANSACTION;

        SELECT @existe = id_estudiante
        FROM dbo.estudiante WITH (UPDLOCK, HOLDLOCK)
        WHERE id_estudiante = @id_estudiante;
        IF @existe IS NULL THROW 52102, N'El estudiante indicado no existe.', 1;

        -- Origen: debe existir, ser del estudiante que solicita y seguir vigente (RN09).
        SELECT @titular = m.id_estudiante, @fin_origen = i.fecha_fin, @inicio_origen = i.fecha_inicio,
               @seccion_origen = i.id_seccion, @curso_origen = s.id_curso, @periodo_origen = s.id_periodo_academico
        FROM dbo.inscripcion_seccion i
        JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = i.id_detalle_matricula
        JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
        JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
        WHERE i.id_inscripcion_seccion = @id_inscripcion_seccion_origen;
        IF @titular IS NULL THROW 52103, N'La inscripción de origen no existe.', 1;
        IF @titular <> @id_estudiante THROW 52104, N'La inscripción de origen pertenece a otro estudiante.', 1;
        IF @fin_origen IS NOT NULL THROW 52105, N'La inscripción de origen ya no está vigente.', 1;

        -- Destino: otra sección abierta del mismo curso y periodo (RN09).
        SELECT @curso_destino = id_curso, @periodo_destino = id_periodo_academico, @estado_destino = estado
        FROM dbo.seccion
        WHERE id_seccion = @id_seccion_destino;
        IF @curso_destino IS NULL THROW 52106, N'La sección de destino no existe.', 1;
        IF @id_seccion_destino = @seccion_origen THROW 52107, N'La sección de destino es la misma que la de origen.', 1;
        IF @curso_destino <> @curso_origen OR @periodo_destino <> @periodo_origen
            THROW 52108, N'La sección de destino debe ser del mismo curso y periodo que la de origen.', 1;
        IF @estado_destino <> 'ABIERTA' THROW 52109, N'La sección de destino no está abierta.', 1;

        -- Plazo de cambios.
        SELECT @inicio_cambio = inicio_cambio, @fin_cambio = fin_cambio
        FROM dbo.periodo_academico
        WHERE id_periodo_academico = @periodo_origen;
        IF @fecha_operacion < @inicio_cambio OR @fecha_operacion >= @fin_cambio
            THROW 52110, N'La operación está fuera del plazo de cambios de sección.', 1;
        IF @fecha_operacion < @inicio_origen
            THROW 52112, N'La solicitud no puede ser anterior a la inscripción de origen.', 1;

        -- Una sola solicitud pendiente por inscripción de origen (RN10). El índice filtrado también lo impide.
        IF EXISTS (SELECT 1 FROM dbo.solicitud_cambio
                   WHERE id_inscripcion_seccion_origen = @id_inscripcion_seccion_origen AND estado = 'PENDIENTE')
            THROW 52111, N'Ya existe una solicitud pendiente para esta inscripción.', 1;

        SET @id_solicitud_cambio = NEXT VALUE FOR dbo.seq_solicitud_cambio;
        INSERT INTO dbo.solicitud_cambio (id_solicitud_cambio, id_inscripcion_seccion_origen, id_seccion_destino, fecha_solicitud, motivo)
        VALUES (@id_solicitud_cambio, @id_inscripcion_seccion_origen, @id_seccion_destino, @fecha_operacion, @motivo);
        -- estado queda en PENDIENTE por su valor DEFAULT.

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- T02 (cancelar). El estudiante titular cancela una solicitud que sigue pendiente. No interviene un gestor.
CREATE OR ALTER PROCEDURE dbo.usp_cancelar_solicitud_cambio
    @id_estudiante       INT,
    @id_solicitud_cambio INT,
    @fecha_operacion     DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @existe INT, @titular INT, @estado VARCHAR(10), @fecha_solicitud DATETIME;

    BEGIN TRY
        IF @fecha_operacion IS NULL SET @fecha_operacion = dbo.fn_ahora_lima();

        BEGIN TRANSACTION;

        SELECT @existe = id_estudiante
        FROM dbo.estudiante WITH (UPDLOCK, HOLDLOCK)
        WHERE id_estudiante = @id_estudiante;
        IF @existe IS NULL THROW 52121, N'El estudiante indicado no existe.', 1;

        SELECT @titular = m.id_estudiante
        FROM dbo.solicitud_cambio sc
        JOIN dbo.inscripcion_seccion i ON i.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
        JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = i.id_detalle_matricula
        JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
        WHERE sc.id_solicitud_cambio = @id_solicitud_cambio;
        IF @titular IS NULL THROW 52122, N'La solicitud indicada no existe.', 1;
        IF @titular <> @id_estudiante THROW 52123, N'La solicitud pertenece a otro estudiante.', 1;

        SELECT @estado = estado, @fecha_solicitud = fecha_solicitud
        FROM dbo.solicitud_cambio WITH (UPDLOCK, HOLDLOCK)
        WHERE id_solicitud_cambio = @id_solicitud_cambio;
        IF @estado <> 'PENDIENTE' THROW 52124, N'Solo se cancela una solicitud pendiente; esta ya tiene un estado final.', 1;
        IF @fecha_operacion < @fecha_solicitud THROW 52125, N'La cancelación no puede ser anterior a la solicitud.', 1;

        UPDATE dbo.solicitud_cambio
        SET estado = 'CANCELADA', fecha_resolucion = @fecha_operacion      -- id_gestor_matricula sigue NULL
        WHERE id_solicitud_cambio = @id_solicitud_cambio AND estado = 'PENDIENTE';

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

-- T03. Resolver una solicitud: el gestor aprueba o rechaza.
-- Si decide aprobar y existe un impedimento de negocio (origen ya cerrado, plazo vencido, destino no abierto,
-- sin vacantes o con cruce), la solicitud queda RECHAZADA con ese motivo y la inscripción original no cambia.
-- Si es viable, cierra el origen, abre el destino y marca APROBADA en una sola transacción.
CREATE OR ALTER PROCEDURE dbo.usp_resolver_solicitud_cambio
    @id_solicitud_cambio  INT,
    @id_gestor_matricula  INT,
    @decision             VARCHAR(10),               -- 'APROBAR' o 'RECHAZAR'
    @motivo_resolucion    NVARCHAR(500) = NULL,      -- obligatorio al rechazar
    @fecha_operacion      DATETIME      = NULL,
    @estado_final         VARCHAR(10)   = NULL OUTPUT,
    @id_inscripcion_nueva INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @existe INT, @id_origen INT, @id_destino INT, @id_detalle INT, @id_matricula INT, @id_estudiante INT,
            @seccion_origen INT, @primera INT, @segunda INT, @estado VARCHAR(10), @fecha_solicitud DATETIME,
            @fin_origen DATETIME, @inicio_origen DATETIME, @capacidad SMALLINT, @estado_destino VARCHAR(10),
            @inicio_cambio DATETIME, @fin_cambio DATETIME, @vigentes INT, @cruce NVARCHAR(200),
            @impedimento NVARCHAR(500);

    SET @estado_final = NULL;
    SET @id_inscripcion_nueva = NULL;

    BEGIN TRY
        IF @fecha_operacion IS NULL SET @fecha_operacion = dbo.fn_ahora_lima();
        IF @decision IS NULL OR @decision NOT IN ('APROBAR', 'RECHAZAR')
            THROW 52201, N'La decisión debe ser APROBAR o RECHAZAR.', 1;
        IF @decision = 'RECHAZAR' AND (@motivo_resolucion IS NULL OR LEN(LTRIM(RTRIM(@motivo_resolucion))) = 0)
            THROW 52202, N'El rechazo requiere un motivo de resolución.', 1;

        -- Datos de la solicitud que nunca cambian: sirven para bloquear en el orden común.
        SELECT @id_origen = sc.id_inscripcion_seccion_origen, @id_destino = sc.id_seccion_destino,
               @id_detalle = i.id_detalle_matricula, @seccion_origen = i.id_seccion,
               @id_matricula = d.id_matricula, @id_estudiante = m.id_estudiante
        FROM dbo.solicitud_cambio sc
        JOIN dbo.inscripcion_seccion i ON i.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
        JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = i.id_detalle_matricula
        JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
        WHERE sc.id_solicitud_cambio = @id_solicitud_cambio;
        IF @id_origen IS NULL THROW 52203, N'La solicitud indicada no existe.', 1;

        SET @primera = CASE WHEN @seccion_origen < @id_destino THEN @seccion_origen ELSE @id_destino END;
        SET @segunda = CASE WHEN @seccion_origen < @id_destino THEN @id_destino ELSE @seccion_origen END;

        BEGIN TRANSACTION;

        -- Protección: estudiante, las dos secciones en orden ascendente y la solicitud.
        SELECT @existe = id_estudiante FROM dbo.estudiante WITH (UPDLOCK, HOLDLOCK) WHERE id_estudiante = @id_estudiante;
        SELECT @existe = id_seccion FROM dbo.seccion WITH (UPDLOCK, HOLDLOCK) WHERE id_seccion = @primera;
        SELECT @existe = id_seccion FROM dbo.seccion WITH (UPDLOCK, HOLDLOCK) WHERE id_seccion = @segunda;

        SELECT @estado = estado, @fecha_solicitud = fecha_solicitud
        FROM dbo.solicitud_cambio WITH (UPDLOCK, HOLDLOCK)
        WHERE id_solicitud_cambio = @id_solicitud_cambio;
        IF @estado <> 'PENDIENTE'
            THROW 52204, N'La solicitud ya tiene un estado final; no se resuelve dos veces.', 1;
        IF @fecha_operacion < @fecha_solicitud
            THROW 52205, N'La resolución no puede ser anterior a la solicitud.', 1;

        -- Autorización a nivel de datos (RN13): debe ser un gestor registrado y responsable
        -- de la sección de origen o de la de destino. La autenticación corresponde a la aplicación.
        IF NOT EXISTS (SELECT 1 FROM dbo.gestor_matricula WHERE id_gestor_matricula = @id_gestor_matricula)
            THROW 52206, N'Solo un gestor de matrícula registrado puede resolver solicitudes.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.seccion
                       WHERE id_seccion IN (@seccion_origen, @id_destino) AND id_gestor_matricula = @id_gestor_matricula)
            THROW 52207, N'El gestor no es responsable de la sección de origen ni de la de destino.', 1;

        IF @decision = 'RECHAZAR'
        BEGIN
            UPDATE dbo.solicitud_cambio
            SET estado = 'RECHAZADA', fecha_resolucion = @fecha_operacion,
                motivo_resolucion = @motivo_resolucion, id_gestor_matricula = @id_gestor_matricula
            WHERE id_solicitud_cambio = @id_solicitud_cambio AND estado = 'PENDIENTE';
            SET @estado_final = 'RECHAZADA';
        END
        ELSE
        BEGIN
            -- Se releen las condiciones: pudieron cambiar desde que se registró la solicitud.
            SELECT @fin_origen = fecha_fin, @inicio_origen = fecha_inicio
            FROM dbo.inscripcion_seccion
            WHERE id_inscripcion_seccion = @id_origen;

            SELECT @capacidad = s.capacidad, @estado_destino = s.estado,
                   @inicio_cambio = p.inicio_cambio, @fin_cambio = p.fin_cambio
            FROM dbo.seccion s
            JOIN dbo.periodo_academico p ON p.id_periodo_academico = s.id_periodo_academico
            WHERE s.id_seccion = @id_destino;

            SELECT @vigentes = COUNT(*)
            FROM dbo.inscripcion_seccion
            WHERE id_seccion = @id_destino AND fecha_fin IS NULL;

            IF @fin_origen IS NOT NULL
                SET @impedimento = N'La inscripción de origen ya no está vigente.';
            ELSE IF @fecha_operacion < @inicio_cambio OR @fecha_operacion >= @fin_cambio
                SET @impedimento = N'La resolución está fuera del plazo de cambios de sección.';
            ELSE IF @estado_destino <> 'ABIERTA'
                SET @impedimento = N'La sección de destino no está abierta.';
            ELSE IF @vigentes >= @capacidad
                SET @impedimento = N'La sección de destino no tiene vacantes disponibles.';
            ELSE
            BEGIN
                -- El horario se compara excluyendo el curso que se está moviendo.
                SELECT TOP (1) @cruce = descripcion
                FROM dbo.fn_cruces_horario(@id_matricula, @id_destino, @id_detalle)
                ORDER BY dia_semana, hora_inicio;
                IF @cruce IS NOT NULL
                    SET @impedimento = N'La sección de destino se cruza con ' + @cruce + N'.';
            END

            IF @impedimento IS NOT NULL
            BEGIN
                -- Decisión negativa del negocio: queda RECHAZADA con motivo; la inscripción original sigue intacta.
                UPDATE dbo.solicitud_cambio
                SET estado = 'RECHAZADA', fecha_resolucion = @fecha_operacion,
                    motivo_resolucion = @impedimento, id_gestor_matricula = @id_gestor_matricula
                WHERE id_solicitud_cambio = @id_solicitud_cambio AND estado = 'PENDIENTE';
                SET @estado_final = 'RECHAZADA';
            END
            ELSE
            BEGIN
                IF @fecha_operacion <= @inicio_origen
                    THROW 52208, N'La fecha del cambio debe ser posterior al inicio de la inscripción de origen.', 1;

                -- Un único instante t: el origen termina en t y el destino empieza en t, sin huecos ni superposición.
                UPDATE dbo.inscripcion_seccion
                SET fecha_fin = @fecha_operacion
                WHERE id_inscripcion_seccion = @id_origen AND fecha_fin IS NULL;

                SET @id_inscripcion_nueva = NEXT VALUE FOR dbo.seq_inscripcion_seccion;
                INSERT INTO dbo.inscripcion_seccion (id_inscripcion_seccion, id_detalle_matricula, id_seccion, id_solicitud_cambio, fecha_inicio, fecha_fin)
                VALUES (@id_inscripcion_nueva, @id_detalle, @id_destino, @id_solicitud_cambio, @fecha_operacion, NULL);

                UPDATE dbo.solicitud_cambio
                SET estado = 'APROBADA', fecha_resolucion = @fecha_operacion,
                    motivo_resolucion = @motivo_resolucion, id_gestor_matricula = @id_gestor_matricula
                WHERE id_solicitud_cambio = @id_solicitud_cambio AND estado = 'PENDIENTE';
                SET @estado_final = 'APROBADA';
            END
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        -- Fallo técnico: se revierten juntos el cierre del origen, la nueva inscripción y el cambio de estado.
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* =====================================================================================
   D. PROCEDIMIENTOS DE REPORTE
   ===================================================================================== */

-- Reporte de ocupación: secciones de un periodo cuya ocupación alcanza un porcentaje mínimo.
-- Usa GROUP BY con HAVING, dos subconsultas correlacionadas y manejo de errores con TRY...CATCH.
--   solicitudes_pendientes_de_ingreso: presión adicional sobre la sección (solicitudes que quieren entrar).
--   otras_secciones_con_vacante: si es 0, el curso entero está saturado y conviene abrir otra sección.
CREATE OR ALTER PROCEDURE dbo.usp_reporte_ocupacion_secciones
    @codigo_periodo    VARCHAR(20),
    @porcentaje_minimo DECIMAL(5,2) = 90
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_periodo INT;

    BEGIN TRY
        IF @porcentaje_minimo IS NULL OR @porcentaje_minimo < 0 OR @porcentaje_minimo > 100
            THROW 52301, N'El porcentaje mínimo debe estar entre 0 y 100.', 1;

        SELECT @id_periodo = id_periodo_academico
        FROM dbo.periodo_academico
        WHERE codigo = @codigo_periodo;
        IF @id_periodo IS NULL
            THROW 52302, N'El periodo académico indicado no existe.', 1;

        SELECT c.codigo AS curso, c.nombre AS nombre_curso, s.codigo AS seccion, s.tipo_dictado, s.estado,
               s.capacidad,
               COUNT(i.id_inscripcion_seccion) AS inscritos,
               s.capacidad - COUNT(i.id_inscripcion_seccion) AS vacantes,
               CAST(100.0 * COUNT(i.id_inscripcion_seccion) / s.capacidad AS DECIMAL(5,1)) AS ocupacion_pct,
               (SELECT COUNT(*)
                FROM dbo.solicitud_cambio sc
                WHERE sc.id_seccion_destino = s.id_seccion AND sc.estado = 'PENDIENTE') AS solicitudes_pendientes_de_ingreso,
               (SELECT COUNT(*)
                FROM dbo.seccion s2
                WHERE s2.id_curso = s.id_curso
                  AND s2.id_periodo_academico = s.id_periodo_academico
                  AND s2.id_seccion <> s.id_seccion
                  AND s2.estado = 'ABIERTA'
                  AND s2.capacidad > (SELECT COUNT(*)
                                      FROM dbo.inscripcion_seccion i2
                                      WHERE i2.id_seccion = s2.id_seccion AND i2.fecha_fin IS NULL)) AS otras_secciones_con_vacante
        FROM dbo.seccion s
        JOIN dbo.curso c ON c.id_curso = s.id_curso
        LEFT JOIN dbo.inscripcion_seccion i ON i.id_seccion = s.id_seccion AND i.fecha_fin IS NULL
        WHERE s.id_periodo_academico = @id_periodo
          AND s.estado <> 'BORRADOR'
        GROUP BY s.id_seccion, s.id_curso, s.id_periodo_academico, c.codigo, c.nombre, s.codigo,
                 s.tipo_dictado, s.estado, s.capacidad
        HAVING 100.0 * COUNT(i.id_inscripcion_seccion) / s.capacidad >= @porcentaje_minimo
        ORDER BY ocupacion_pct DESC, solicitudes_pendientes_de_ingreso DESC, c.codigo, s.codigo;
    END TRY
    BEGIN CATCH
        DECLARE @mensaje NVARCHAR(2048) = N'usp_reporte_ocupacion_secciones: ' + ERROR_MESSAGE();
        DECLARE @numero INT = CASE WHEN ERROR_NUMBER() >= 50000 THEN ERROR_NUMBER() ELSE 52399 END;
        THROW @numero, @mensaje, 1;
    END CATCH
END
GO

-- Reporte de solicitudes pendientes y su viabilidad, en orden de llegada.
-- Usa un cursor porque el resultado de cada solicitud depende de las anteriores: una solicitud viable
-- compromete una vacante del destino y libera una del origen. IF/ELSE clasifica cada caso.
-- Es una consulta de apoyo: no aprueba ni rechaza. La decisión se registra con usp_resolver_solicitud_cambio.
CREATE OR ALTER PROCEDURE dbo.usp_reporte_solicitudes_pendientes
    @codigo_periodo   VARCHAR(20),
    @fecha_referencia DATETIME = NULL,
    @solo_detalle     BIT = 0          -- 1: devuelve solo el detalle (permite capturarlo con INSERT ... EXEC)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @id_periodo INT, @inicio_cambio DATETIME, @fin_cambio DATETIME,
            @id_solicitud INT, @fecha_solicitud DATETIME, @id_origen INT, @id_destino INT, @id_detalle INT,
            @id_matricula INT, @estado_destino VARCHAR(10), @disponibles INT, @cruce NVARCHAR(200),
            @diagnostico VARCHAR(20), @detalle NVARCHAR(250);

    DECLARE @vacantes TABLE (id_seccion INT PRIMARY KEY, disponibles INT NOT NULL);
    -- Sección que tendría cada curso si se aprobaran las solicitudes viables ya recorridas.
    DECLARE @traslados TABLE (id_detalle_matricula INT PRIMARY KEY, id_seccion INT NOT NULL);
    DECLARE @reporte TABLE (orden INT IDENTITY(1,1) PRIMARY KEY, id_solicitud_cambio INT, fecha_solicitud DATETIME,
                            id_seccion_origen INT, id_seccion_destino INT, vacantes_destino INT,
                            diagnostico VARCHAR(20), detalle NVARCHAR(250));

    BEGIN TRY
        SELECT @id_periodo = id_periodo_academico, @inicio_cambio = inicio_cambio, @fin_cambio = fin_cambio
        FROM dbo.periodo_academico
        WHERE codigo = @codigo_periodo;
        IF @id_periodo IS NULL
            THROW 52311, N'El periodo académico indicado no existe.', 1;
        IF @fecha_referencia IS NULL SET @fecha_referencia = dbo.fn_ahora_lima();

        -- Vacantes de partida de cada sección del periodo (capacidad menos inscripciones vigentes).
        INSERT INTO @vacantes (id_seccion, disponibles)
        SELECT s.id_seccion, dbo.fn_vacantes_seccion(s.id_seccion)
        FROM dbo.seccion s
        WHERE s.id_periodo_academico = @id_periodo;

        -- Solicitudes pendientes del periodo, de la más antigua a la más reciente.
        DECLARE cur_pendientes CURSOR LOCAL FAST_FORWARD FOR
            SELECT sc.id_solicitud_cambio, sc.fecha_solicitud, i.id_seccion, sc.id_seccion_destino,
                   i.id_detalle_matricula, d.id_matricula, sd.estado
            FROM dbo.solicitud_cambio sc
            JOIN dbo.inscripcion_seccion i ON i.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
            JOIN dbo.detalle_matricula d ON d.id_detalle_matricula = i.id_detalle_matricula
            JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
            WHERE sc.estado = 'PENDIENTE' AND sd.id_periodo_academico = @id_periodo
            ORDER BY sc.fecha_solicitud, sc.id_solicitud_cambio;

        OPEN cur_pendientes;
        FETCH NEXT FROM cur_pendientes
            INTO @id_solicitud, @fecha_solicitud, @id_origen, @id_destino, @id_detalle, @id_matricula, @estado_destino;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @cruce = NULL;
            SELECT @disponibles = disponibles FROM @vacantes WHERE id_seccion = @id_destino;

            IF @fecha_referencia < @inicio_cambio OR @fecha_referencia >= @fin_cambio
            BEGIN
                SET @diagnostico = 'FUERA_DE_PLAZO';
                SET @detalle = N'La fecha de referencia está fuera del plazo de cambios.';
            END
            ELSE IF @estado_destino <> 'ABIERTA'
            BEGIN
                SET @diagnostico = 'DESTINO_NO_ABIERTO';
                SET @detalle = N'La sección de destino está en estado ' + @estado_destino + N'.';
            END
            ELSE IF @disponibles <= 0
            BEGIN
                SET @diagnostico = 'SIN_VACANTES';
                SET @detalle = N'El destino no tiene vacantes, o las comprometen solicitudes anteriores.';
            END
            ELSE
            BEGIN
                -- El horario se compara con el que tendría el estudiante si se aprobaran sus solicitudes viables
                -- anteriores: cada curso cuenta en su sección simulada (@traslados) y, si no tiene, en la vigente.
                -- Es la misma regla de fn_cruces_horario (RN06).
                SELECT TOP (1) @cruce = c.codigo + N' ' + s.codigo + N' ('
                         + CHOOSE(bv.dia_semana, N'lunes', N'martes', N'miércoles', N'jueves', N'viernes', N'sábado', N'domingo')
                         + N' ' + CONVERT(NCHAR(5), bv.hora_inicio, 108) + N'-' + CONVERT(NCHAR(5), bv.hora_fin, 108) + N')'
                FROM dbo.detalle_matricula d
                JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.fecha_fin IS NULL
                LEFT JOIN @traslados t ON t.id_detalle_matricula = d.id_detalle_matricula
                JOIN dbo.seccion s ON s.id_seccion = ISNULL(t.id_seccion, i.id_seccion)
                JOIN dbo.curso c ON c.id_curso = d.id_curso
                JOIN dbo.bloque_horario bv ON bv.id_seccion = s.id_seccion
                JOIN dbo.bloque_horario bn ON bn.id_seccion = @id_destino
                                          AND bn.dia_semana = bv.dia_semana
                                          AND bn.hora_inicio < bv.hora_fin
                                          AND bv.hora_inicio < bn.hora_fin
                WHERE d.id_matricula = @id_matricula AND d.id_detalle_matricula <> @id_detalle
                ORDER BY bv.dia_semana, bv.hora_inicio;

                IF @cruce IS NOT NULL
                BEGIN
                    SET @diagnostico = 'CRUCE_DE_HORARIO';
                    SET @detalle = N'Se cruza con ' + @cruce + N'.';
                END
                ELSE
                BEGIN
                    SET @diagnostico = 'VIABLE';
                    SET @detalle = N'Hay vacante y el horario es compatible.';
                    -- La solicitud viable ocupa una vacante del destino, libera una del origen
                    -- y cambia el horario del estudiante para sus solicitudes siguientes.
                    UPDATE @vacantes SET disponibles = disponibles - 1 WHERE id_seccion = @id_destino;
                    UPDATE @vacantes SET disponibles = disponibles + 1 WHERE id_seccion = @id_origen;
                    INSERT INTO @traslados (id_detalle_matricula, id_seccion) VALUES (@id_detalle, @id_destino);
                END
            END

            INSERT INTO @reporte (id_solicitud_cambio, fecha_solicitud, id_seccion_origen, id_seccion_destino,
                                  vacantes_destino, diagnostico, detalle)
            VALUES (@id_solicitud, @fecha_solicitud, @id_origen, @id_destino, @disponibles, @diagnostico, @detalle);

            FETCH NEXT FROM cur_pendientes
                INTO @id_solicitud, @fecha_solicitud, @id_origen, @id_destino, @id_detalle, @id_matricula, @estado_destino;
        END

        CLOSE cur_pendientes;
        DEALLOCATE cur_pendientes;

        -- Resultado 1: detalle en orden de llegada.
        SELECT r.orden, r.id_solicitud_cambio, r.fecha_solicitud, c.codigo AS curso,
               so.codigo AS seccion_origen, sd.codigo AS seccion_destino,
               r.vacantes_destino, r.diagnostico, r.detalle
        FROM @reporte r
        JOIN dbo.seccion so ON so.id_seccion = r.id_seccion_origen
        JOIN dbo.seccion sd ON sd.id_seccion = r.id_seccion_destino
        JOIN dbo.curso c ON c.id_curso = sd.id_curso
        ORDER BY r.orden;

        -- Resultado 2: resumen por diagnóstico.
        IF @solo_detalle = 0
            SELECT r.diagnostico, COUNT(*) AS solicitudes,
                   CAST(100.0 * COUNT(*) / NULLIF((SELECT COUNT(*) FROM @reporte), 0) AS DECIMAL(5,1)) AS porcentaje
            FROM @reporte r
            GROUP BY r.diagnostico
            ORDER BY solicitudes DESC, r.diagnostico;
    END TRY
    BEGIN CATCH
        IF CURSOR_STATUS('local', 'cur_pendientes') >= 0 CLOSE cur_pendientes;
        IF CURSOR_STATUS('local', 'cur_pendientes') >= -1 DEALLOCATE cur_pendientes;
        THROW;
    END CATCH
END
GO

/* =====================================================================================
   E. TRIGGERS DE CONTROL
   El historial ya lo conserva el modelo: inscripcion_seccion guarda cada versión y solicitud_cambio
   cada decisión. Estos triggers controlan que ese historial y los cupos no se alteren aunque alguien
   escriba en las tablas sin pasar por los procedimientos. Trabajan sobre conjuntos de filas (inserted
   y deleted) y no devuelven datos.
   ===================================================================================== */

-- Control de cupo (RN05): ninguna inscripción vigente nueva puede superar la capacidad ni entrar a una sección no abierta.
CREATE OR ALTER TRIGGER dbo.tr_inscripcion_seccion_cupo
ON dbo.inscripcion_seccion
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE fecha_fin IS NULL) RETURN;

    -- La fila de cada sección afectada se bloquea hasta el final de la transacción.
    DECLARE @bloqueadas INT;
    SELECT @bloqueadas = COUNT(*)
    FROM dbo.seccion s WITH (UPDLOCK, HOLDLOCK)
    WHERE s.id_seccion IN (SELECT n.id_seccion FROM inserted n WHERE n.fecha_fin IS NULL);

    IF EXISTS (SELECT 1
               FROM inserted n
               JOIN dbo.seccion s ON s.id_seccion = n.id_seccion
               WHERE n.fecha_fin IS NULL AND s.estado <> 'ABIERTA')
        THROW 53001, N'Control de cupo: solo se inscribe en secciones abiertas.', 1;

    IF EXISTS (SELECT 1
               FROM dbo.seccion s
               WHERE s.id_seccion IN (SELECT n.id_seccion FROM inserted n WHERE n.fecha_fin IS NULL)
                 AND (SELECT COUNT(*) FROM dbo.inscripcion_seccion i
                      WHERE i.id_seccion = s.id_seccion AND i.fecha_fin IS NULL) > s.capacidad)
        THROW 53002, N'Control de cupo: la inscripción supera la capacidad de la sección.', 1;
END
GO

-- Protección del historial (RN08): una inscripción no se elimina y solo admite un cambio, cerrar la vigente.
CREATE OR ALTER TRIGGER dbo.tr_inscripcion_seccion_historial
ON dbo.inscripcion_seccion
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        THROW 53003, N'Historial protegido: las inscripciones no se eliminan.', 1;

    IF UPDATE(id_inscripcion_seccion)
        THROW 53004, N'Historial protegido: el identificador de una inscripción no se modifica.', 1;

    IF EXISTS (SELECT 1
               FROM deleted v
               JOIN inserted n ON n.id_inscripcion_seccion = v.id_inscripcion_seccion
               WHERE v.fecha_fin IS NOT NULL                                  -- ya era una versión histórica
                  OR n.id_detalle_matricula <> v.id_detalle_matricula
                  OR n.id_seccion <> v.id_seccion
                  OR n.fecha_inicio <> v.fecha_inicio
                  OR ISNULL(n.id_solicitud_cambio, -1) <> ISNULL(v.id_solicitud_cambio, -1))
        THROW 53005, N'Historial protegido: una inscripción solo admite el cierre de su vigencia (fecha_fin).', 1;
END
GO

-- Protección de la resolución (RN10): un estado final no se modifica y una solicitud no se elimina.
CREATE OR ALTER TRIGGER dbo.tr_solicitud_cambio_resolucion
ON dbo.solicitud_cambio
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        THROW 53006, N'Resolución protegida: las solicitudes no se eliminan; se cancelan o se resuelven.', 1;

    IF UPDATE(id_solicitud_cambio)
        THROW 53007, N'Resolución protegida: el identificador de una solicitud no se modifica.', 1;

    IF EXISTS (SELECT 1
               FROM deleted v
               JOIN inserted n ON n.id_solicitud_cambio = v.id_solicitud_cambio
               WHERE v.estado <> 'PENDIENTE'                                  -- ya tenía estado final
                  OR n.id_inscripcion_seccion_origen <> v.id_inscripcion_seccion_origen
                  OR n.id_seccion_destino <> v.id_seccion_destino
                  OR n.fecha_solicitud <> v.fecha_solicitud
                  OR n.motivo <> v.motivo)
        THROW 53008, N'Resolución protegida: solo una solicitud pendiente cambia de estado, sin alterar su origen, destino, fecha ni motivo.', 1;
END
GO

-- Control de la oferta (RN05, RN12 y casos CP12 y CP13).
CREATE OR ALTER TRIGGER dbo.tr_seccion_oferta
ON dbo.seccion
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- La capacidad no baja de la ocupación vigente.
    IF EXISTS (SELECT 1
               FROM inserted n
               WHERE n.capacidad < (SELECT COUNT(*) FROM dbo.inscripcion_seccion i
                                    WHERE i.id_seccion = n.id_seccion AND i.fecha_fin IS NULL))
        THROW 53011, N'Control de oferta: la capacidad no puede ser menor que las inscripciones vigentes de la sección.', 1;

    -- Curso y periodo quedan congelados cuando la sección ya fue usada.
    IF EXISTS (SELECT 1
               FROM inserted n
               JOIN deleted v ON v.id_seccion = n.id_seccion
               WHERE (n.id_curso <> v.id_curso OR n.id_periodo_academico <> v.id_periodo_academico)
                 AND EXISTS (SELECT 1 FROM dbo.inscripcion_seccion i WHERE i.id_seccion = n.id_seccion))
        THROW 53012, N'Control de oferta: no se cambia el curso ni el periodo de una sección que ya tiene inscripciones.', 1;

    -- Para estar ABIERTA necesita docente y bloques acordes con su tipo de dictado.
    IF EXISTS (SELECT 1
               FROM inserted n
               WHERE n.estado = 'ABIERTA'
                 AND (NOT EXISTS (SELECT 1 FROM dbo.asignacion_docente ad WHERE ad.id_seccion = n.id_seccion)
                      OR (n.tipo_dictado IN ('SINCRONA', 'MIXTA')
                          AND NOT EXISTS (SELECT 1 FROM dbo.bloque_horario b WHERE b.id_seccion = n.id_seccion))
                      OR (n.tipo_dictado = 'ASINCRONA'
                          AND EXISTS (SELECT 1 FROM dbo.bloque_horario b WHERE b.id_seccion = n.id_seccion))))
        THROW 53013, N'Control de oferta: una sección abierta necesita al menos un docente y bloques horarios acordes con su tipo de dictado.', 1;
END
GO

-- Control de prerrequisitos (RN03 y caso CP07): mismo plan y sin dependencias circulares.
CREATE OR ALTER TRIGGER dbo.tr_prerrequisito_control
ON dbo.prerrequisito
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1
               FROM inserted n
               JOIN dbo.curso_plan o ON o.id_curso_plan = n.id_curso_plan_objetivo
               JOIN dbo.curso_plan q ON q.id_curso_plan = n.id_curso_plan_requerido
               WHERE o.id_plan_estudio <> q.id_plan_estudio)
        THROW 53021, N'Control de prerrequisitos: los dos cursos deben pertenecer al mismo plan de estudios.', 1;

    -- Desde cada prerrequisito nuevo se recorre la cadena de requisitos; si vuelve al curso de partida, hay un ciclo.
    DECLARE @ciclos INT;
    WITH camino AS (
        SELECT n.id_curso_plan_objetivo AS origen, n.id_curso_plan_requerido AS actual, 1 AS nivel
        FROM inserted n
        UNION ALL
        SELECT c.origen, pr.id_curso_plan_requerido, c.nivel + 1
        FROM camino c
        JOIN dbo.prerrequisito pr ON pr.id_curso_plan_objetivo = c.actual
        WHERE c.actual <> c.origen AND c.nivel < 60
    )
    SELECT @ciclos = COUNT(*) FROM camino WHERE actual = origen;

    IF @ciclos > 0
        THROW 53022, N'Control de prerrequisitos: el prerrequisito crea una dependencia circular entre cursos.', 1;
END
GO

EXEC dbo.usp_sincronizar_secuencias;
GO

-- Inventario de lo creado.
SELECT o.type_desc AS tipo, COUNT(*) AS cantidad
FROM sys.objects o
WHERE o.is_ms_shipped = 0
  AND o.type IN ('SO', 'FN', 'IF', 'P', 'TR')
GROUP BY o.type_desc
ORDER BY o.type_desc;
PRINT N'OBJETOS_PROGRAMABLES_CREADOS';
GO
