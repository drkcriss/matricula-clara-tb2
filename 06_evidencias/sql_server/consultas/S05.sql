SET NOCOUNT ON;
SELECT t.tramo, COUNT(*) AS estudiantes,
       CAST(100.0 * COUNT(*) / (SELECT COUNT(*)
                                FROM dbo.matricula m2
                                JOIN dbo.periodo_academico p2 ON p2.id_periodo_academico = m2.id_periodo_academico
                                WHERE p2.codigo = '2026-20') AS DECIMAL(5,1)) AS porcentaje,
       MIN(t.creditos) AS creditos_minimos, MAX(t.creditos) AS creditos_maximos
FROM (SELECT m.id_matricula, SUM(c.creditos) AS creditos,
             CASE WHEN SUM(c.creditos) >= p.limite_creditos - 1 THEN '1. En el límite (21 a 22)'
                  WHEN SUM(c.creditos) >= 17 THEN '2. Carga completa (17 a 20.5)'
                  WHEN SUM(c.creditos) >= 12 THEN '3. Carga media (12 a 16.5)'
                  ELSE '4. Carga parcial (menos de 12)' END AS tramo
      FROM dbo.matricula m
      JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
      JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
      JOIN dbo.curso c ON c.id_curso = d.id_curso
      WHERE p.codigo = '2026-20'
      GROUP BY m.id_matricula, p.limite_creditos) t
GROUP BY t.tramo
ORDER BY t.tramo;
