SET NOCOUNT ON;
SELECT CONVERT(VARCHAR(16), x.fecha, 120) AS fecha, x.evento, x.detalle
FROM (
    SELECT d.fecha_registro AS fecha, 1 AS paso, 'Curso matriculado' AS evento,
           CAST(c.codigo + ' en la sección ' + s.codigo AS NVARCHAR(200)) AS detalle
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.id_solicitud_cambio IS NULL
    JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
    UNION ALL
    SELECT sc.fecha_solicitud, 2, 'Solicitud de cambio',
           CAST(CONCAT('Solicitud ', sc.id_solicitud_cambio, ': ', c.codigo, ' de ', so.codigo, ' a ', sd.codigo) AS NVARCHAR(200))
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.inscripcion_seccion io ON io.id_detalle_matricula = d.id_detalle_matricula
    JOIN dbo.solicitud_cambio sc ON sc.id_inscripcion_seccion_origen = io.id_inscripcion_seccion
    JOIN dbo.seccion so ON so.id_seccion = io.id_seccion
    JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
    UNION ALL
    SELECT sc.fecha_resolucion, 3, 'Solicitud ' + LOWER(sc.estado),
           CAST(CONCAT('Solicitud ', sc.id_solicitud_cambio,
                       CASE WHEN sc.id_gestor_matricula IS NULL THEN ' cerrada por el estudiante'
                            ELSE ' resuelta por el gestor ' + g.codigo END,
                       CASE WHEN sc.motivo_resolucion IS NULL THEN N'' ELSE N': ' + sc.motivo_resolucion END) AS NVARCHAR(200))
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.inscripcion_seccion io ON io.id_detalle_matricula = d.id_detalle_matricula
    JOIN dbo.solicitud_cambio sc ON sc.id_inscripcion_seccion_origen = io.id_inscripcion_seccion
    LEFT JOIN dbo.gestor_matricula g ON g.id_gestor_matricula = sc.id_gestor_matricula
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20' AND sc.fecha_resolucion IS NOT NULL
    UNION ALL
    SELECT i.fecha_inicio, 4, 'Nueva sección vigente',
           CAST(c.codigo + ' pasa a la sección ' + s.codigo AS NVARCHAR(200))
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.id_solicitud_cambio IS NOT NULL
    JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
) x
ORDER BY x.fecha, x.paso;
