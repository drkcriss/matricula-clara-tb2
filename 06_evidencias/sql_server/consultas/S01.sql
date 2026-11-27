SET NOCOUNT ON;
SELECT s.codigo AS seccion, s.tipo_dictado, s.capacidad,
       dbo.fn_vacantes_seccion(s.id_seccion) AS vacantes,
       ISNULL((SELECT STRING_AGG(CHOOSE(b.dia_semana, 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom') + ' '
                                 + CONVERT(CHAR(5), b.hora_inicio, 108) + '-' + CONVERT(CHAR(5), b.hora_fin, 108), ', ')
                      WITHIN GROUP (ORDER BY b.dia_semana, b.hora_inicio)
               FROM dbo.bloque_horario b
               WHERE b.id_seccion = s.id_seccion), 'sin bloques de asistencia') AS horario,
       (SELECT STRING_AGG(d.nombres + N' ' + d.apellidos, N'; ') WITHIN GROUP (ORDER BY d.apellidos)
        FROM dbo.asignacion_docente ad
        JOIN dbo.docente d ON d.id_docente = ad.id_docente
        WHERE ad.id_seccion = s.id_seccion) AS docentes,
       g.codigo AS gestor
FROM dbo.seccion s
JOIN dbo.curso c ON c.id_curso = s.id_curso
JOIN dbo.periodo_academico p ON p.id_periodo_academico = s.id_periodo_academico
JOIN dbo.gestor_matricula g ON g.id_gestor_matricula = s.id_gestor_matricula
WHERE p.codigo = '2026-20' AND c.codigo = 'BDD201' AND s.estado = 'ABIERTA'
  AND dbo.fn_vacantes_seccion(s.id_seccion) > 0
ORDER BY vacantes DESC, s.codigo;
