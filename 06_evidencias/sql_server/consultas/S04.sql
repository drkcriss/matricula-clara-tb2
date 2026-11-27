SET NOCOUNT ON;
SELECT h.dia, CONVERT(CHAR(5), h.hora_inicio, 108) AS inicio, CONVERT(CHAR(5), h.hora_fin, 108) AS fin,
       h.curso, h.nombre_curso, h.seccion, h.tipo_dictado
FROM dbo.fn_horario_estudiante('E20250202', '2026-20') h
ORDER BY h.dia_semana, h.hora_inicio;
