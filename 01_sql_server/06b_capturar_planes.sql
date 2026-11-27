-- Matrícula Clara | TB2 | Script 06b: las dos consultas medidas en el script 06, con SET STATISTICS XML ON.
-- Devuelve el plan de ejecución REAL de cada una en XML. Lo usa 03_fuentes/generar_evidencias_sql.py para guardar
-- los archivos .sqlplan de 06_evidencias/sql_server/planes (se abren con doble clic en SSMS).
SET NOCOUNT ON;
DECLARE @id_seccion INT = (SELECT TOP (1) s.id_seccion          -- primera sección abierta de BDD201 en 2026-20
                           FROM dbo.seccion s
                           JOIN dbo.curso c ON c.id_curso = s.id_curso
                           JOIN dbo.periodo_academico p ON p.id_periodo_academico = s.id_periodo_academico
                           WHERE p.codigo = '2026-20' AND c.codigo = 'BDD201' AND s.estado = 'ABIERTA'
                           ORDER BY s.codigo);
SET STATISTICS XML ON;
-- Consulta A: inscritos vigentes de una sección
SELECT COUNT(*) AS inscritos_vigentes
FROM dbo.inscripcion_seccion
WHERE id_seccion = @id_seccion AND fecha_fin IS NULL;
SET STATISTICS XML OFF;
GO
SET STATISTICS XML ON;
-- Consulta B: reporte de ocupación
EXEC dbo.usp_reporte_ocupacion_secciones @codigo_periodo = '2026-20', @porcentaje_minimo = 100;
SET STATISTICS XML OFF;
GO
