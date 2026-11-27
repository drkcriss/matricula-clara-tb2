-- Matrícula Clara | TB2 | Caso CP03 con dos sesiones reales | VERIFICACIÓN
-- Estado final de la sección de prueba y de los dos estudiantes que compitieron por su única vacante.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
SELECT c.codigo AS curso, s.codigo AS seccion, s.capacidad,
       s.capacidad - dbo.fn_vacantes_seccion(s.id_seccion) AS inscritos_vigentes,
       dbo.fn_vacantes_seccion(s.id_seccion) AS vacantes
FROM dbo.seccion s
JOIN dbo.curso c ON c.id_curso = s.id_curso
WHERE s.id_seccion = 900001;

SELECT e.codigo AS estudiante,
       CASE e.id_estudiante WHEN 900001 THEN 'A' ELSE 'B' END AS sesion,
       (SELECT COUNT(*)
        FROM dbo.matricula m
        JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
        JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.fecha_fin IS NULL
        WHERE m.id_estudiante = e.id_estudiante) AS inscripciones_vigentes
FROM dbo.estudiante e
WHERE e.id_estudiante IN (900001, 900002)
ORDER BY e.id_estudiante;
GO
