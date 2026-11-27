SET NOCOUNT ON;
SELECT c.codigo AS curso, c.nombre, c.creditos, cp.ciclo_sugerido,
       CASE cp.es_obligatorio WHEN 1 THEN 'Obligatorio' ELSE 'Electivo' END AS tipo,
       (SELECT COUNT(*)
        FROM dbo.seccion s
        WHERE s.id_curso = c.id_curso AND s.id_periodo_academico = m.id_periodo_academico
          AND s.estado = 'ABIERTA' AND dbo.fn_vacantes_seccion(s.id_seccion) > 0) AS secciones_con_vacante,
       p.limite_creditos - dbo.fn_creditos_matricula(m.id_matricula) AS creditos_disponibles,
       CASE WHEN c.creditos <= p.limite_creditos - dbo.fn_creditos_matricula(m.id_matricula)
            THEN 'Sí' ELSE 'No: supera el límite' END AS cabe_en_la_matricula
FROM dbo.estudiante e
JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
JOIN dbo.curso_plan cp ON cp.id_plan_estudio = m.id_plan_estudio
JOIN dbo.curso c ON c.id_curso = cp.id_curso
WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
  AND NOT EXISTS (SELECT 1 FROM dbo.antecedente_academico a
                  WHERE a.id_estudiante = e.id_estudiante AND a.id_curso = c.id_curso)
  AND NOT EXISTS (SELECT 1 FROM dbo.detalle_matricula d
                  WHERE d.id_matricula = m.id_matricula AND d.id_curso = c.id_curso)
  AND NOT EXISTS (SELECT 1
                  FROM dbo.prerrequisito pr
                  JOIN dbo.curso_plan cpr ON cpr.id_curso_plan = pr.id_curso_plan_requerido
                  WHERE pr.id_curso_plan_objetivo = cp.id_curso_plan
                    AND NOT EXISTS (SELECT 1 FROM dbo.antecedente_academico a2
                                    WHERE a2.id_estudiante = e.id_estudiante AND a2.id_curso = cpr.id_curso
                                      AND a2.fecha_aprobacion < p.fecha_inicio_clases))
ORDER BY cp.ciclo_sugerido, c.codigo;
