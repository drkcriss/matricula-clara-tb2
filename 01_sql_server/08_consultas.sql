-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 08: las 12 consultas de la base relacional (sección 4.4.1 del informe).
-- Están organizadas en cuatro bloques de tres consultas, uno por integrante. Cada consulta indica la pregunta
-- que resuelve y la técnica principal. Son de solo lectura: no modifican datos.
-- Los resultados reales de cada una están en 06_evidencias/sql_server/consultas.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
GO

/* =====================================================================================
   BLOQUE A. OFERTA ACADÉMICA Y CUPOS
   ===================================================================================== */

-- >>> S01
-- Pregunta: ¿qué secciones abiertas de Diseño de Base de Datos (BDD201) tienen vacantes en 2026-20,
--           en qué horario se dictan y con qué docente?
-- Técnica: JOIN de cuatro tablas, función escalar fn_vacantes_seccion y STRING_AGG en subconsultas.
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
GO

-- >>> S02
-- Pregunta: ¿qué secciones de 2026-20 están completas, cuántas solicitudes pendientes quieren entrar a cada una
--           y queda alguna otra sección del mismo curso con vacante?
-- Técnica: procedimiento almacenado con GROUP BY + HAVING, subconsultas correlacionadas y TRY...CATCH.
EXEC dbo.usp_reporte_ocupacion_secciones @codigo_periodo = '2026-20', @porcentaje_minimo = 100;
GO

-- >>> S03
-- Pregunta: ¿qué secciones de 2026-20 siguen en BORRADOR y qué les falta para poder abrirse?
-- Técnica: subconsultas con EXISTS / NOT EXISTS y CASE. Es la misma regla que aplica el trigger tr_seccion_oferta.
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
GO

/* =====================================================================================
   BLOQUE B. MATRÍCULA Y HORARIO DEL ESTUDIANTE
   ===================================================================================== */

-- >>> S04
-- Pregunta: ¿cuál es el horario semanal vigente del estudiante E20250202 en 2026-20?
-- Técnica: función con valores de tabla en línea (fn_horario_estudiante) usada como una tabla más.
SELECT h.dia, CONVERT(CHAR(5), h.hora_inicio, 108) AS inicio, CONVERT(CHAR(5), h.hora_fin, 108) AS fin,
       h.curso, h.nombre_curso, h.seccion, h.tipo_dictado
FROM dbo.fn_horario_estudiante('E20250202', '2026-20') h
ORDER BY h.dia_semana, h.hora_inicio;
GO

-- >>> S05
-- Pregunta: ¿cómo se distribuye la carga de créditos de los matriculados en 2026-20 frente al límite de 22?
-- Técnica: tabla derivada con SUM y GROUP BY, clasificación con CASE y porcentaje con una subconsulta escalar.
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
GO

-- >>> S06
-- Pregunta: ¿qué cursos de su plan puede agregar todavía el estudiante E20250202 en 2026-20
--           (no aprobados, no matriculados y con todos los prerrequisitos aprobados) y cuántas secciones con vacante hay?
-- Técnica: NOT EXISTS anidado (un curso está habilitado si no existe un prerrequisito sin aprobar).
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
GO

/* =====================================================================================
   BLOQUE C. SOLICITUDES DE CAMBIO Y DECISIONES
   ===================================================================================== */

-- >>> S07
-- Pregunta: ¿por qué secciones pasó el estudiante E20230149 en Fundamentos de Gestión Empresarial (ADM101) durante 2026-10
--           y qué solicitud originó cada cambio?
-- Técnica: versiones de inscripcion_seccion con LEFT JOIN a la solicitud que las creó (la inicial no tiene).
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
GO

-- >>> S08
-- Pregunta: ¿cuántas solicitudes resolvió cada gestor, qué proporción aprobó y cuánto demoró en promedio?
-- Técnica: funciones de agregación con CASE, DATEDIFF y HAVING para dejar a los gestores con 50 o más resoluciones.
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
GO

-- >>> S09
-- Pregunta: de las solicitudes pendientes de 2026-20, ¿cuáles podrían aprobarse hoy si se atienden en orden de llegada?
-- Técnica: procedimiento almacenado con CURSOR, IF/ELSE y TRY...CATCH. Devuelve el detalle y un resumen.
EXEC dbo.usp_reporte_solicitudes_pendientes @codigo_periodo = '2026-20', @fecha_referencia = '2026-08-19T12:00:00';
GO

/* =====================================================================================
   BLOQUE D. SEGUIMIENTO Y ANÁLISIS
   ===================================================================================== */

-- >>> S10
-- Pregunta: ¿qué ocurrió, en orden, con la matrícula del estudiante E20250202 en 2026-20?
-- Técnica: UNION ALL de cuatro consultas con la misma forma (fecha, paso, evento, detalle), ordenadas por fecha.
SELECT CONVERT(VARCHAR(16), x.fecha, 120) AS fecha, x.evento, x.detalle
FROM (
    SELECT d.fecha_registro AS fecha, 1 AS paso, 'Curso matriculado' AS evento,
           CAST(c.codigo + ' en la sección ' + s.codigo AS NVARCHAR(200)) AS detalle
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.id_solicitud_cambio IS NULL
    JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
    UNION ALL
    SELECT sc.fecha_solicitud, 2, 'Solicitud de cambio',
           CAST(CONCAT('Solicitud ', sc.id_solicitud_cambio, ': ', c.codigo, ' de ', so.codigo, ' a ', sd.codigo) AS NVARCHAR(200))
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.inscripcion_seccion io ON io.id_detalle_matricula = d.id_detalle_matricula
    JOIN dbo.solicitud_cambio sc ON sc.id_inscripcion_seccion_origen = io.id_inscripcion_seccion
    JOIN dbo.seccion so ON so.id_seccion = io.id_seccion
    JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
    UNION ALL
    SELECT sc.fecha_resolucion, 3, 'Solicitud ' + LOWER(sc.estado),
           CAST(CONCAT('Solicitud ', sc.id_solicitud_cambio,
                       CASE WHEN sc.id_gestor_matricula IS NULL THEN ' cerrada por el estudiante'
                            ELSE ' resuelta por el gestor ' + g.codigo END,
                       CASE WHEN sc.motivo_resolucion IS NULL THEN N'' ELSE N': ' + sc.motivo_resolucion END) AS NVARCHAR(200))
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.inscripcion_seccion io ON io.id_detalle_matricula = d.id_detalle_matricula
    JOIN dbo.solicitud_cambio sc ON sc.id_inscripcion_seccion_origen = io.id_inscripcion_seccion
    LEFT JOIN dbo.gestor_matricula g ON g.id_gestor_matricula = sc.id_gestor_matricula
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20' AND sc.fecha_resolucion IS NOT NULL
    UNION ALL
    SELECT i.fecha_inicio, 4, 'Nueva sección vigente',
           CAST(c.codigo + ' pasa a la sección ' + s.codigo AS NVARCHAR(200))
    FROM dbo.estudiante e
    JOIN dbo.matricula m ON m.id_estudiante = e.id_estudiante
    JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
    JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
    JOIN dbo.curso c ON c.id_curso = d.id_curso
    JOIN dbo.inscripcion_seccion i ON i.id_detalle_matricula = d.id_detalle_matricula AND i.id_solicitud_cambio IS NOT NULL
    JOIN dbo.seccion s ON s.id_seccion = i.id_seccion
    WHERE e.codigo = 'E20250202' AND p.codigo = '2026-20'
) x
ORDER BY x.fecha, x.paso;
GO

-- >>> S11
-- Pregunta: ¿qué cursos de 2026-20 tienen más matriculados que el promedio y cuál es su ocupación?
-- Técnica: subconsulta en HAVING (promedio de matriculados por curso) y subconsulta correlacionada para la capacidad.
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
GO

-- >>> S12
-- Pregunta: ¿por qué se rechazan las solicitudes de cambio en cada periodo?
-- Técnica: clasificación del motivo con CASE y LIKE, GROUP BY y porcentaje sobre el total del periodo (subconsulta correlacionada).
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
GO
