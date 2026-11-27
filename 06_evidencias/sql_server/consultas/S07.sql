SET NOCOUNT ON;
SELECT ROW_NUMBER() OVER (ORDER BY i.fecha_inicio) AS version, s.codigo AS seccion,
       CONVERT(VARCHAR(16), i.fecha_inicio, 120) AS desde,
       ISNULL(CONVERT(VARCHAR(16), i.fecha_fin, 120), 'vigente') AS hasta,
       CASE WHEN i.id_solicitud_cambio IS NULL THEN 'Inscripción inicial'
            ELSE CONCAT('Solicitud ', sc.id_solicitud_cambio, ' aprobada por ', g.codigo) END AS origen,
       ISNULL(sc.motivo, N'') AS motivo_del_estudiante
FROM dbo.estudiante e
JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
JOIN dbo.curso c ON c.id_curso = d.id_curso
JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula
JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
LEFT JOIN dbo.solicitud_cambio sc ON sc.id_solicitud_cambio = i.id_solicitud_cambio
LEFT JOIN dbo.gestor_matricula g ON g.id_gestor_matricula = sc.id_gestor_matricula
WHERE e.codigo = 'E20230149' AND p.codigo = '2026-10' AND c.codigo = 'ADM101'
ORDER BY i.fecha_inicio;
