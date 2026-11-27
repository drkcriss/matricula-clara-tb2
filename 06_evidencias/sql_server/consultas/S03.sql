SET NOCOUNT ON;
SELECT c.codigo AS curso, s.codigo AS seccion, s.tipo_dictado, s.capacidad,
       CASE WHEN NOT EXISTS (SELECT 1 FROM dbo.asignacion_docente ad WHERE ad.id_seccion = s.id_seccion)
            THEN 'Falta docente'
            WHEN s.tipo_dictado IN ('SINCRONA', 'MIXTA')
                 AND NOT EXISTS (SELECT 1 FROM dbo.bloque_horario b WHERE b.id_seccion = s.id_seccion)
            THEN 'Falta bloque horario'
            ELSE 'Completa: puede abrirse' END AS situacion,
       g.nombres + N' ' + g.apellidos AS gestor_responsable
FROM dbo.seccion s
JOIN dbo.curso c ON c.id_curso = s.id_curso
JOIN dbo.periodo_academico p ON p.id_periodo_academico = s.id_periodo_academico
JOIN dbo.gestor_matricula g ON g.id_gestor_matricula = s.id_gestor_matricula
WHERE p.codigo = '2026-20' AND s.estado = 'BORRADOR'
ORDER BY situacion, c.codigo, s.codigo;
