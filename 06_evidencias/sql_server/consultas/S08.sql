SET NOCOUNT ON;
SELECT g.codigo AS gestor, g.nombres + N' ' + g.apellidos AS nombre,
       COUNT(*) AS resueltas,
       SUM(CASE WHEN sc.estado = 'APROBADA' THEN 1 ELSE 0 END) AS aprobadas,
       SUM(CASE WHEN sc.estado = 'RECHAZADA' THEN 1 ELSE 0 END) AS rechazadas,
       CAST(100.0 * SUM(CASE WHEN sc.estado = 'APROBADA' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS aprobacion_pct,
       CAST(AVG(1.0 * DATEDIFF(MINUTE, sc.fecha_solicitud, sc.fecha_resolucion)) / 60 AS DECIMAL(6,1)) AS horas_promedio
FROM dbo.solicitud_cambio sc
JOIN dbo.gestor_matricula g ON g.id_gestor_matricula = sc.id_gestor_matricula
WHERE sc.estado IN ('APROBADA', 'RECHAZADA')
GROUP BY g.codigo, g.nombres, g.apellidos
HAVING COUNT(*) >= 50
ORDER BY resueltas DESC;
