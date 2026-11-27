SET NOCOUNT ON;
SELECT p.codigo AS periodo, x.causa, COUNT(*) AS rechazos,
       CAST(100.0 * COUNT(*) / (SELECT COUNT(*)
                                FROM dbo.solicitud_cambio sc2
                                JOIN dbo.seccion sd2 ON sd2.id_seccion = sc2.id_seccion_destino
                                WHERE sc2.estado = 'RECHAZADA' AND sd2.id_periodo_academico = p.id_periodo_academico)
            AS DECIMAL(5,1)) AS porcentaje_del_periodo
FROM dbo.solicitud_cambio sc
JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
JOIN dbo.periodo_academico p ON p.id_periodo_academico = sd.id_periodo_academico
CROSS APPLY (SELECT CASE WHEN sc.motivo_resolucion LIKE N'%no tiene vacantes%' THEN 'Destino sin vacantes'
                         WHEN sc.motivo_resolucion LIKE N'%se cruza con%' THEN 'Cruce de horario'
                         WHEN sc.motivo_resolucion LIKE N'%no está abierta%' THEN 'Destino no abierto'
                         ELSE 'Criterio del gestor' END AS causa) x
WHERE sc.estado = 'RECHAZADA'
GROUP BY p.id_periodo_academico, p.codigo, x.causa
ORDER BY p.codigo, rechazos DESC;
