SET NOCOUNT ON;
SELECT TOP (10) c.codigo AS curso, c.nombre, COUNT(*) AS matriculados,
       (SELECT COUNT(*) FROM dbo.seccion s
        WHERE s.id_curso = c.id_curso AND s.id_periodo_academico = 3 AND s.estado <> 'BORRADOR') AS secciones,
       (SELECT SUM(s.capacidad) FROM dbo.seccion s
        WHERE s.id_curso = c.id_curso AND s.id_periodo_academico = 3 AND s.estado <> 'BORRADOR') AS capacidad_total,
       CAST(100.0 * COUNT(*) / (SELECT SUM(s.capacidad) FROM dbo.seccion s
                                WHERE s.id_curso = c.id_curso AND s.id_periodo_academico = 3 AND s.estado <> 'BORRADOR')
            AS DECIMAL(5,1)) AS ocupacion_pct
FROM dbo.detalle_matricula d
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
JOIN dbo.curso c ON c.id_curso = d.id_curso
WHERE m.id_periodo_academico = 3
GROUP BY c.id_curso, c.codigo, c.nombre
HAVING COUNT(*) > (SELECT AVG(1.0 * t.matriculados)
                   FROM (SELECT COUNT(*) AS matriculados
                         FROM dbo.detalle_matricula d2
                         JOIN dbo.matricula m2 ON m2.id_matricula = d2.id_matricula
                         WHERE m2.id_periodo_academico = 3
                         GROUP BY d2.id_curso) t)
ORDER BY ocupacion_pct DESC, matriculados DESC;
