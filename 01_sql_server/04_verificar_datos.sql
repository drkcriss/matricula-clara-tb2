-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 04: verificación de las reglas de negocio sobre los datos cargados (solo lectura).
-- Las restricciones del esquema (PK, FK, UNIQUE, CHECK, índices filtrados) ya rechazaron lo que podían rechazar
-- durante la carga. Este script comprueba lo que necesita mirar varias filas o varias tablas a la vez:
-- cupos, cruces de horario, créditos, prerrequisitos, continuidad de los cambios y coherencia de la oferta.
-- Cada fila del resultado es una regla; "incumplimientos" debe ser 0 en todas.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
DECLARE @r TABLE (codigo CHAR(3), regla VARCHAR(5), descripcion NVARCHAR(200), incumplimientos INT);

-- V01 | RN05: ninguna sección supera su capacidad con inscripciones vigentes.
INSERT INTO @r SELECT 'V01', 'RN05', N'Secciones con más inscritos vigentes que capacidad', COUNT(*)
FROM dbo.seccion s
WHERE (SELECT COUNT(*) FROM dbo.inscripcion_seccion i WHERE i.id_seccion = s.id_seccion AND i.fecha_fin IS NULL) > s.capacidad;

-- V02 | RN08: cada curso matriculado tiene exactamente una inscripción vigente.
INSERT INTO @r SELECT 'V02', 'RN08', N'Cursos matriculados sin exactamente una inscripción vigente', COUNT(*)
FROM dbo.detalle_matricula d
WHERE (SELECT COUNT(*) FROM dbo.inscripcion_seccion i WHERE i.id_detalle_matricula = d.id_detalle_matricula AND i.fecha_fin IS NULL) <> 1;

-- V03 | RN08: cada curso matriculado tiene exactamente una inscripción inicial (sin solicitud).
INSERT INTO @r SELECT 'V03', 'RN08', N'Cursos matriculados sin exactamente una inscripción inicial', COUNT(*)
FROM dbo.detalle_matricula d
WHERE (SELECT COUNT(*) FROM dbo.inscripcion_seccion i WHERE i.id_detalle_matricula = d.id_detalle_matricula AND i.id_solicitud_cambio IS NULL) <> 1;

-- V04 | RN06: dentro de una matrícula, los bloques de las secciones vigentes no se superponen.
INSERT INTO @r SELECT 'V04', 'RN06', N'Pares de bloques vigentes que se cruzan en una misma matrícula', COUNT(*)
FROM dbo.detalle_matricula d1
JOIN dbo.inscripcion_seccion i1 ON i1.id_detalle_matricula = d1.id_detalle_matricula AND i1.fecha_fin IS NULL
JOIN dbo.bloque_horario b1 ON b1.id_seccion = i1.id_seccion
JOIN dbo.detalle_matricula d2 ON d2.id_matricula = d1.id_matricula AND d2.id_detalle_matricula > d1.id_detalle_matricula
JOIN dbo.inscripcion_seccion i2 ON i2.id_detalle_matricula = d2.id_detalle_matricula AND i2.fecha_fin IS NULL
JOIN dbo.bloque_horario b2 ON b2.id_seccion = i2.id_seccion
WHERE b1.dia_semana = b2.dia_semana AND b1.hora_inicio < b2.hora_fin AND b2.hora_inicio < b1.hora_fin;

-- V05 | RN07: la suma de créditos de la matrícula no supera el límite del periodo.
INSERT INTO @r SELECT 'V05', 'RN07', N'Matrículas que superan el límite de créditos del periodo', COUNT(*)
FROM (SELECT m.id_matricula
      FROM dbo.matricula m
      JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
      JOIN dbo.detalle_matricula d ON d.id_matricula = m.id_matricula
      JOIN dbo.curso c ON c.id_curso = d.id_curso
      GROUP BY m.id_matricula, p.limite_creditos
      HAVING SUM(c.creditos) > p.limite_creditos) x;

-- V06 | RN03: todo curso matriculado pertenece al plan aplicado en la matrícula.
INSERT INTO @r SELECT 'V06', 'RN03', N'Cursos matriculados que no pertenecen al plan aplicado', COUNT(*)
FROM dbo.detalle_matricula d
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
WHERE NOT EXISTS (SELECT 1 FROM dbo.curso_plan cp WHERE cp.id_plan_estudio = m.id_plan_estudio AND cp.id_curso = d.id_curso);

-- V07 | RN04: todos los prerrequisitos directos estaban aprobados antes del inicio de clases.
INSERT INTO @r SELECT 'V07', 'RN04', N'Cursos matriculados con algún prerrequisito sin aprobar', COUNT(*)
FROM dbo.detalle_matricula d
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
JOIN dbo.curso_plan cpo ON cpo.id_plan_estudio = m.id_plan_estudio AND cpo.id_curso = d.id_curso
JOIN dbo.prerrequisito pr ON pr.id_curso_plan_objetivo = cpo.id_curso_plan
JOIN dbo.curso_plan cpr ON cpr.id_curso_plan = pr.id_curso_plan_requerido
WHERE NOT EXISTS (SELECT 1 FROM dbo.antecedente_academico a
                  WHERE a.id_estudiante = m.id_estudiante AND a.id_curso = cpr.id_curso
                    AND a.fecha_aprobacion < p.fecha_inicio_clases);

-- V08 | RN04: no se matricula un curso que ya estaba aprobado antes del periodo.
INSERT INTO @r SELECT 'V08', 'RN04', N'Cursos matriculados que ya estaban aprobados', COUNT(*)
FROM dbo.detalle_matricula d
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
JOIN dbo.antecedente_academico a ON a.id_estudiante = m.id_estudiante AND a.id_curso = d.id_curso
WHERE a.fecha_aprobacion < p.fecha_inicio_clases;

-- V09 | RN09: el destino es otra sección del mismo curso y periodo que el origen.
INSERT INTO @r SELECT 'V09', 'RN09', N'Solicitudes con destino de otro curso o periodo, o igual al origen', COUNT(*)
FROM dbo.solicitud_cambio sc
JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
JOIN dbo.seccion so ON so.id_seccion = io.id_seccion
JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
WHERE so.id_curso <> sd.id_curso OR so.id_periodo_academico <> sd.id_periodo_academico OR so.id_seccion = sd.id_seccion;

-- V10 | RN11: una solicitud aprobada produce exactamente una inscripción; las demás, ninguna.
INSERT INTO @r SELECT 'V10', 'RN11', N'Solicitudes cuyo número de inscripciones generadas no corresponde a su estado', COUNT(*)
FROM dbo.solicitud_cambio sc
WHERE (SELECT COUNT(*) FROM dbo.inscripcion_seccion i WHERE i.id_solicitud_cambio = sc.id_solicitud_cambio)
      <> CASE WHEN sc.estado = 'APROBADA' THEN 1 ELSE 0 END;

-- V11 | RN08 y RN11: el cambio cierra el origen y abre el destino en el mismo instante, sobre el mismo curso.
INSERT INTO @r SELECT 'V11', 'RN08', N'Cambios aprobados con hueco, superposición, otro curso o destino distinto', COUNT(*)
FROM dbo.solicitud_cambio sc
JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
JOIN dbo.inscripcion_seccion inu ON inu.id_solicitud_cambio = sc.id_solicitud_cambio
WHERE sc.estado = 'APROBADA'
  AND (io.fecha_fin IS NULL OR io.fecha_fin <> inu.fecha_inicio OR inu.fecha_inicio <> sc.fecha_resolucion
       OR io.id_detalle_matricula <> inu.id_detalle_matricula OR inu.id_seccion <> sc.id_seccion_destino);

-- V12 | Oferta: una sección ABIERTA tiene docente y sus bloques corresponden al tipo de dictado.
INSERT INTO @r SELECT 'V12', 'RN12', N'Secciones abiertas sin docente o con bloques incoherentes con su tipo', COUNT(*)
FROM dbo.seccion s
WHERE s.estado = 'ABIERTA'
  AND (NOT EXISTS (SELECT 1 FROM dbo.asignacion_docente ad WHERE ad.id_seccion = s.id_seccion)
       OR (s.tipo_dictado IN ('SINCRONA', 'MIXTA') AND NOT EXISTS (SELECT 1 FROM dbo.bloque_horario b WHERE b.id_seccion = s.id_seccion))
       OR (s.tipo_dictado = 'ASINCRONA' AND EXISTS (SELECT 1 FROM dbo.bloque_horario b WHERE b.id_seccion = s.id_seccion)));

-- V13 | RN02: los cursos se confirmaron dentro de la ventana de matrícula del periodo.
INSERT INTO @r SELECT 'V13', 'RN02', N'Cursos confirmados fuera de la ventana de matrícula', COUNT(*)
FROM dbo.detalle_matricula d
JOIN dbo.matricula m ON m.id_matricula = d.id_matricula
JOIN dbo.periodo_academico p ON p.id_periodo_academico = m.id_periodo_academico
WHERE d.fecha_registro < p.inicio_matricula OR d.fecha_registro >= p.fin_matricula
   OR m.fecha_registro < p.inicio_matricula OR m.fecha_registro >= p.fin_matricula;

-- V14 | RN09: las solicitudes se registraron y resolvieron dentro de la ventana de cambios.
INSERT INTO @r SELECT 'V14', 'RN09', N'Solicitudes registradas o resueltas fuera de la ventana de cambios', COUNT(*)
FROM dbo.solicitud_cambio sc
JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
JOIN dbo.periodo_academico p ON p.id_periodo_academico = sd.id_periodo_academico
WHERE sc.fecha_solicitud < p.inicio_cambio OR sc.fecha_solicitud >= p.fin_cambio
   OR (sc.fecha_resolucion IS NOT NULL AND (sc.fecha_resolucion < p.inicio_cambio OR sc.fecha_resolucion >= p.fin_cambio));

-- V15 | RN03: los dos cursos de un prerrequisito pertenecen al mismo plan.
INSERT INTO @r SELECT 'V15', 'RN03', N'Prerrequisitos entre cursos de planes distintos', COUNT(*)
FROM dbo.prerrequisito pr
JOIN dbo.curso_plan o ON o.id_curso_plan = pr.id_curso_plan_objetivo
JOIN dbo.curso_plan q ON q.id_curso_plan = pr.id_curso_plan_requerido
WHERE o.id_plan_estudio <> q.id_plan_estudio;

-- V16 | RN03: ningún curso depende de sí mismo a través de otros (sin ciclos).
WITH camino AS (
    SELECT pr.id_curso_plan_objetivo AS origen, pr.id_curso_plan_requerido AS actual, 1 AS nivel
    FROM dbo.prerrequisito pr
    UNION ALL
    SELECT c.origen, pr.id_curso_plan_requerido, c.nivel + 1
    FROM camino c
    JOIN dbo.prerrequisito pr ON pr.id_curso_plan_objetivo = c.actual
    WHERE c.actual <> c.origen AND c.nivel < 50
)
INSERT INTO @r SELECT 'V16', 'RN03', N'Cursos que dependen de sí mismos a través de otros', COUNT(DISTINCT origen)
FROM camino WHERE actual = origen;

-- V17 | RN02: no existe una matrícula sin cursos.
INSERT INTO @r SELECT 'V17', 'RN02', N'Matrículas sin ningún curso', COUNT(*)
FROM dbo.matricula m
WHERE NOT EXISTS (SELECT 1 FROM dbo.detalle_matricula d WHERE d.id_matricula = m.id_matricula);

-- V18 | RN13: quien aprobó o rechazó es el gestor responsable de la sección de origen o de la de destino.
INSERT INTO @r SELECT 'V18', 'RN13', N'Resoluciones registradas por un gestor ajeno a las dos secciones', COUNT(*)
FROM dbo.solicitud_cambio sc
JOIN dbo.inscripcion_seccion io ON io.id_inscripcion_seccion = sc.id_inscripcion_seccion_origen
JOIN dbo.seccion so ON so.id_seccion = io.id_seccion
JOIN dbo.seccion sd ON sd.id_seccion = sc.id_seccion_destino
WHERE sc.estado IN ('APROBADA', 'RECHAZADA')
  AND sc.id_gestor_matricula NOT IN (so.id_gestor_matricula, sd.id_gestor_matricula);

SELECT codigo, regla, descripcion, incumplimientos FROM @r ORDER BY codigo;

SELECT COUNT(*) AS reglas_verificadas,
       SUM(CASE WHEN incumplimientos = 0 THEN 1 ELSE 0 END) AS reglas_sin_incumplimientos,
       SUM(incumplimientos) AS incumplimientos_totales
FROM @r;

IF EXISTS (SELECT 1 FROM @r WHERE incumplimientos <> 0)
    THROW 51020, N'Los datos cargados incumplen al menos una regla de negocio.', 1;
PRINT N'DATOS_COHERENTES_CON_LAS_REGLAS_DE_NEGOCIO';
GO
