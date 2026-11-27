-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 06: medición, análisis y mejora de planes de ejecución.
-- Consulta A (ruta crítica): contar las inscripciones vigentes de una sección. La ejecutan el procedimiento de
--   matrícula, el de cambio, el trigger de cupo y fn_vacantes_seccion cada vez que se confirma un cupo.
-- Consulta B (reporte): usp_reporte_ocupacion_secciones, que agrupa esas inscripciones y usa subconsultas.
-- Se mide en tres momentos con SET STATISTICS IO:
--   1. ANTES ......... sin índice por id_seccion.
--   2. MEJORA 1 ...... índice no agrupado filtrado (id_seccion) WHERE fecha_fin IS NULL.
--   3. MEJORA 2 ...... el mismo índice con INCLUDE (fecha_fin): es la versión que queda en la base.
-- En SSMS: activar "Incluir plan de ejecución real" (Ctrl+M) para ver los operadores de cada medición.
-- Los planes reales de cada momento están guardados como .sqlplan en 06_evidencias/sql_server/planes.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('tempdb..#medir') IS NOT NULL DROP PROCEDURE #medir;
GO
-- Ejecuta las dos consultas con STATISTICS IO y, además, 265 conteos de cupo seguidos (uno por sección del
-- periodo 2026-20), como los que dispara una pantalla de oferta o una ráfaga de matrículas.
CREATE PROCEDURE #medir @momento NVARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_seccion INT = (SELECT TOP (1) s.id_seccion          -- primera sección abierta de BDD201 en 2026-20
                               FROM dbo.seccion s
                               JOIN dbo.curso c ON c.id_curso = s.id_curso
                               JOIN dbo.periodo_academico p ON p.id_periodo_academico = s.id_periodo_academico
                               WHERE p.codigo = '2026-20' AND c.codigo = 'BDD201' AND s.estado = 'ABIERTA'
                               ORDER BY s.codigo);
    DECLARE @inicio DATETIME2, @id INT, @vigentes INT, @consultas INT = 0;

    PRINT N'--- ' + @momento + N' | consulta A: inscritos vigentes de una sección ---';
    SET STATISTICS IO ON;
    SELECT @momento AS momento, COUNT(*) AS inscritos_vigentes
    FROM dbo.inscripcion_seccion
    WHERE id_seccion = @id_seccion AND fecha_fin IS NULL;
    SET STATISTICS IO OFF;

    PRINT N'--- ' + @momento + N' | consulta B: reporte de ocupación al 100 % ---';
    SET STATISTICS IO ON;
    EXEC dbo.usp_reporte_ocupacion_secciones @codigo_periodo = '2026-20', @porcentaje_minimo = 100;
    SET STATISTICS IO OFF;

    SET @inicio = SYSDATETIME();
    DECLARE cur_secciones CURSOR LOCAL FAST_FORWARD FOR
        SELECT id_seccion FROM dbo.seccion WHERE id_periodo_academico = 3 ORDER BY id_seccion;
    OPEN cur_secciones;
    FETCH NEXT FROM cur_secciones INTO @id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT @vigentes = COUNT(*) FROM dbo.inscripcion_seccion WHERE id_seccion = @id AND fecha_fin IS NULL;
        SET @consultas += 1;
        FETCH NEXT FROM cur_secciones INTO @id;
    END
    CLOSE cur_secciones;
    DEALLOCATE cur_secciones;
    SELECT @momento AS momento, @consultas AS conteos_de_cupo_seguidos, DATEDIFF(MILLISECOND, @inicio, SYSDATETIME()) AS milisegundos;
END
GO

PRINT N'=== 1. ANTES: inscripcion_seccion no tiene un índice que empiece por id_seccion ===';
DROP INDEX IF EXISTS ix_inscripcion_seccion_seccion_vigente ON dbo.inscripcion_seccion;
GO
SELECT i.name AS indice, i.type_desc AS tipo, i.is_unique AS es_unico, ISNULL(i.filter_definition, N'') AS filtro,
       ps.row_count AS filas, ps.used_page_count AS paginas
FROM sys.indexes i
JOIN sys.dm_db_partition_stats ps ON ps.object_id = i.object_id AND ps.index_id = i.index_id
WHERE i.object_id = OBJECT_ID(N'dbo.inscripcion_seccion')
ORDER BY i.index_id;
EXEC #medir N'1 ANTES';
GO

PRINT N'=== 2. MEJORA 1: índice no agrupado filtrado sobre las inscripciones vigentes ===';
-- Clave id_seccion: el WHERE de la consulta A y el JOIN de la consulta B empiezan por esa columna.
-- Filtro fecha_fin IS NULL: solo se indexan las filas vigentes, que son las que cuenta el control de cupo.
CREATE NONCLUSTERED INDEX ix_inscripcion_seccion_seccion_vigente
    ON dbo.inscripcion_seccion (id_seccion)
    WHERE fecha_fin IS NULL;
GO
EXEC #medir N'2 MEJORA 1';
GO

PRINT N'=== 3. MEJORA 2: el mismo índice con INCLUDE (fecha_fin) ===';
-- El plan de la mejora 1 todavía visitaba la tabla por cada fila (Key Lookup) para comprobar fecha_fin IS NULL.
-- Al incluir fecha_fin en el nivel hoja, el índice cubre la consulta y ese acceso desaparece.
CREATE NONCLUSTERED INDEX ix_inscripcion_seccion_seccion_vigente
    ON dbo.inscripcion_seccion (id_seccion)
    INCLUDE (fecha_fin)
    WHERE fecha_fin IS NULL
    WITH (DROP_EXISTING = ON);
GO
UPDATE STATISTICS dbo.inscripcion_seccion WITH FULLSCAN;
GO
EXEC #medir N'3 MEJORA 2';
GO

PRINT N'=== 4. Estado final del índice, sus estadísticas y su uso ===';
SELECT i.name AS indice, i.type_desc AS tipo, i.is_unique AS es_unico, ISNULL(i.filter_definition, N'') AS filtro,
       ps.row_count AS filas, ps.used_page_count AS paginas
FROM sys.indexes i
JOIN sys.dm_db_partition_stats ps ON ps.object_id = i.object_id AND ps.index_id = i.index_id
WHERE i.object_id = OBJECT_ID(N'dbo.inscripcion_seccion')
ORDER BY i.index_id;

-- Estadística del índice (semana 11): con una variable, el optimizador estima filas = filas x densidad.
SELECT sp.rows AS filas_en_la_estadistica, sp.unfiltered_rows AS filas_de_la_tabla, sp.steps AS pasos_del_histograma,
       sp.rows_sampled AS filas_muestreadas, CONVERT(VARCHAR(19), sp.last_updated, 120) AS ultima_actualizacion
FROM sys.stats st
CROSS APPLY sys.dm_db_stats_properties(st.object_id, st.stats_id) sp
WHERE st.object_id = OBJECT_ID(N'dbo.inscripcion_seccion') AND st.name = N'ix_inscripcion_seccion_seccion_vigente';

SELECT COUNT(DISTINCT id_seccion) AS secciones_con_vigentes,
       COUNT(*) AS inscripciones_vigentes,
       CAST(1.0 * COUNT(*) / COUNT(DISTINCT id_seccion) AS DECIMAL(6,1)) AS filas_estimadas_por_seccion
FROM dbo.inscripcion_seccion
WHERE fecha_fin IS NULL;

SELECT i.name AS indice, ISNULL(us.user_seeks, 0) AS busquedas, ISNULL(us.user_scans, 0) AS recorridos,
       ISNULL(us.user_updates, 0) AS actualizaciones
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats us
       ON us.object_id = i.object_id AND us.index_id = i.index_id AND us.database_id = DB_ID()
WHERE i.object_id = OBJECT_ID(N'dbo.inscripcion_seccion')
ORDER BY i.index_id;
PRINT N'OPTIMIZACION_APLICADA';
GO
