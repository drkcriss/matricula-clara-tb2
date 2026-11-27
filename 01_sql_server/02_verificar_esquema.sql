-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 02: verificación del esquema (solo lectura). Es la misma consulta del TB1 aplicada a MatriculaClara_TB2_Dev.
-- Contrasta tipos, nulabilidad, PK y las 24 relaciones con el diccionario del informe (sección 4.2.1.1).
-- Puede ejecutarse antes o después de cargar datos y de crear los objetos programables: solo cuenta tablas,
-- columnas y restricciones, así que los procedimientos, funciones, triggers, secuencias e índices de apoyo no la alteran.
USE MatriculaClara_TB2_Dev;
GO
IF @@TRANCOUNT <> 0
BEGIN
    RAISERROR(N'Ejecutar la verificacion desde una conexion nueva sin transacciones previas.',16,1);
    RETURN;
END;
SET NOCOUNT ON;
IF DB_NAME() <> N'MatriculaClara_TB2_Dev'
    THROW 51000, N'La verificacion solo admite MatriculaClara_TB2_Dev.', 1;
DECLARE @expected_columns TABLE (TableName sysname, ColumnName sysname, TypeSQL nvarchar(60), IsNullable bit, IsPrimary bit);
INSERT INTO @expected_columns VALUES
    (N'carrera', N'id_carrera', N'int', 0, 1),
    (N'carrera', N'codigo', N'varchar(15)', 0, 0),
    (N'carrera', N'nombre', N'nvarchar(120)', 0, 0),
    (N'plan_estudio', N'id_plan_estudio', N'int', 0, 1),
    (N'plan_estudio', N'id_carrera', N'int', 0, 0),
    (N'plan_estudio', N'version', N'varchar(20)', 0, 0),
    (N'plan_estudio', N'fecha_vigencia', N'date', 0, 0),
    (N'curso', N'id_curso', N'int', 0, 1),
    (N'curso', N'codigo', N'varchar(20)', 0, 0),
    (N'curso', N'nombre', N'nvarchar(150)', 0, 0),
    (N'curso', N'creditos', N'decimal(4,1)', 0, 0),
    (N'curso_plan', N'id_curso_plan', N'int', 0, 1),
    (N'curso_plan', N'id_plan_estudio', N'int', 0, 0),
    (N'curso_plan', N'id_curso', N'int', 0, 0),
    (N'curso_plan', N'ciclo_sugerido', N'tinyint', 0, 0),
    (N'curso_plan', N'es_obligatorio', N'bit', 0, 0),
    (N'prerrequisito', N'id_prerrequisito', N'int', 0, 1),
    (N'prerrequisito', N'id_curso_plan_objetivo', N'int', 0, 0),
    (N'prerrequisito', N'id_curso_plan_requerido', N'int', 0, 0),
    (N'estudiante', N'id_estudiante', N'int', 0, 1),
    (N'estudiante', N'codigo', N'varchar(20)', 0, 0),
    (N'estudiante', N'nombres', N'nvarchar(80)', 0, 0),
    (N'estudiante', N'apellidos', N'nvarchar(100)', 0, 0),
    (N'estudiante', N'correo', N'nvarchar(254)', 0, 0),
    (N'antecedente_academico', N'id_antecedente_academico', N'int', 0, 1),
    (N'antecedente_academico', N'id_estudiante', N'int', 0, 0),
    (N'antecedente_academico', N'id_curso', N'int', 0, 0),
    (N'antecedente_academico', N'fecha_aprobacion', N'date', 0, 0),
    (N'antecedente_academico', N'referencia_validacion', N'nvarchar(150)', 0, 0),
    (N'periodo_academico', N'id_periodo_academico', N'int', 0, 1),
    (N'periodo_academico', N'codigo', N'varchar(20)', 0, 0),
    (N'periodo_academico', N'fecha_inicio_clases', N'date', 0, 0),
    (N'periodo_academico', N'fecha_fin_clases', N'date', 0, 0),
    (N'periodo_academico', N'inicio_matricula', N'datetime', 0, 0),
    (N'periodo_academico', N'fin_matricula', N'datetime', 0, 0),
    (N'periodo_academico', N'inicio_cambio', N'datetime', 0, 0),
    (N'periodo_academico', N'fin_cambio', N'datetime', 0, 0),
    (N'periodo_academico', N'limite_creditos', N'decimal(4,1)', 0, 0),
    (N'gestor_matricula', N'id_gestor_matricula', N'int', 0, 1),
    (N'gestor_matricula', N'codigo', N'varchar(20)', 0, 0),
    (N'gestor_matricula', N'nombres', N'nvarchar(80)', 0, 0),
    (N'gestor_matricula', N'apellidos', N'nvarchar(100)', 0, 0),
    (N'seccion', N'id_seccion', N'int', 0, 1),
    (N'seccion', N'id_curso', N'int', 0, 0),
    (N'seccion', N'id_periodo_academico', N'int', 0, 0),
    (N'seccion', N'codigo', N'varchar(20)', 0, 0),
    (N'seccion', N'capacidad', N'smallint', 0, 0),
    (N'seccion', N'tipo_dictado', N'varchar(12)', 0, 0),
    (N'seccion', N'estado', N'varchar(10)', 0, 0),
    (N'seccion', N'id_gestor_matricula', N'int', 0, 0),
    (N'bloque_horario', N'id_bloque_horario', N'int', 0, 1),
    (N'bloque_horario', N'id_seccion', N'int', 0, 0),
    (N'bloque_horario', N'dia_semana', N'tinyint', 0, 0),
    (N'bloque_horario', N'hora_inicio', N'time(0)', 0, 0),
    (N'bloque_horario', N'hora_fin', N'time(0)', 0, 0),
    (N'docente', N'id_docente', N'int', 0, 1),
    (N'docente', N'codigo', N'varchar(20)', 0, 0),
    (N'docente', N'nombres', N'nvarchar(80)', 0, 0),
    (N'docente', N'apellidos', N'nvarchar(100)', 0, 0),
    (N'asignacion_docente', N'id_asignacion_docente', N'int', 0, 1),
    (N'asignacion_docente', N'id_docente', N'int', 0, 0),
    (N'asignacion_docente', N'id_seccion', N'int', 0, 0),
    (N'matricula', N'id_matricula', N'int', 0, 1),
    (N'matricula', N'id_estudiante', N'int', 0, 0),
    (N'matricula', N'id_periodo_academico', N'int', 0, 0),
    (N'matricula', N'id_plan_estudio', N'int', 0, 0),
    (N'matricula', N'fecha_registro', N'datetime', 0, 0),
    (N'detalle_matricula', N'id_detalle_matricula', N'int', 0, 1),
    (N'detalle_matricula', N'id_matricula', N'int', 0, 0),
    (N'detalle_matricula', N'id_curso', N'int', 0, 0),
    (N'detalle_matricula', N'fecha_registro', N'datetime', 0, 0),
    (N'inscripcion_seccion', N'id_inscripcion_seccion', N'int', 0, 1),
    (N'inscripcion_seccion', N'id_detalle_matricula', N'int', 0, 0),
    (N'inscripcion_seccion', N'id_seccion', N'int', 0, 0),
    (N'inscripcion_seccion', N'id_solicitud_cambio', N'int', 1, 0),
    (N'inscripcion_seccion', N'fecha_inicio', N'datetime', 0, 0),
    (N'inscripcion_seccion', N'fecha_fin', N'datetime', 1, 0),
    (N'solicitud_cambio', N'id_solicitud_cambio', N'int', 0, 1),
    (N'solicitud_cambio', N'id_inscripcion_seccion_origen', N'int', 0, 0),
    (N'solicitud_cambio', N'id_seccion_destino', N'int', 0, 0),
    (N'solicitud_cambio', N'fecha_solicitud', N'datetime', 0, 0),
    (N'solicitud_cambio', N'motivo', N'nvarchar(500)', 0, 0),
    (N'solicitud_cambio', N'estado', N'varchar(10)', 0, 0),
    (N'solicitud_cambio', N'fecha_resolucion', N'datetime', 1, 0),
    (N'solicitud_cambio', N'motivo_resolucion', N'nvarchar(500)', 1, 0),
    (N'solicitud_cambio', N'id_gestor_matricula', N'int', 1, 0);
DECLARE @expected_fk TABLE (TableName sysname, ColumnName sysname, ReferencedTable sysname, ReferencedColumn sysname);
INSERT INTO @expected_fk VALUES
    (N'plan_estudio', N'id_carrera', N'carrera', N'id_carrera'),
    (N'curso_plan', N'id_plan_estudio', N'plan_estudio', N'id_plan_estudio'),
    (N'curso_plan', N'id_curso', N'curso', N'id_curso'),
    (N'prerrequisito', N'id_curso_plan_objetivo', N'curso_plan', N'id_curso_plan'),
    (N'prerrequisito', N'id_curso_plan_requerido', N'curso_plan', N'id_curso_plan'),
    (N'antecedente_academico', N'id_estudiante', N'estudiante', N'id_estudiante'),
    (N'antecedente_academico', N'id_curso', N'curso', N'id_curso'),
    (N'seccion', N'id_curso', N'curso', N'id_curso'),
    (N'seccion', N'id_periodo_academico', N'periodo_academico', N'id_periodo_academico'),
    (N'seccion', N'id_gestor_matricula', N'gestor_matricula', N'id_gestor_matricula'),
    (N'bloque_horario', N'id_seccion', N'seccion', N'id_seccion'),
    (N'asignacion_docente', N'id_docente', N'docente', N'id_docente'),
    (N'asignacion_docente', N'id_seccion', N'seccion', N'id_seccion'),
    (N'matricula', N'id_estudiante', N'estudiante', N'id_estudiante'),
    (N'matricula', N'id_periodo_academico', N'periodo_academico', N'id_periodo_academico'),
    (N'matricula', N'id_plan_estudio', N'plan_estudio', N'id_plan_estudio'),
    (N'detalle_matricula', N'id_matricula', N'matricula', N'id_matricula'),
    (N'detalle_matricula', N'id_curso', N'curso', N'id_curso'),
    (N'inscripcion_seccion', N'id_detalle_matricula', N'detalle_matricula', N'id_detalle_matricula'),
    (N'inscripcion_seccion', N'id_seccion', N'seccion', N'id_seccion'),
    (N'inscripcion_seccion', N'id_solicitud_cambio', N'solicitud_cambio', N'id_solicitud_cambio'),
    (N'solicitud_cambio', N'id_inscripcion_seccion_origen', N'inscripcion_seccion', N'id_inscripcion_seccion'),
    (N'solicitud_cambio', N'id_seccion_destino', N'seccion', N'id_seccion'),
    (N'solicitud_cambio', N'id_gestor_matricula', N'gestor_matricula', N'id_gestor_matricula');
DECLARE @expected_defaults TABLE (TableName sysname, ColumnName sysname, DefaultSQL nvarchar(60));
INSERT INTO @expected_defaults VALUES
    (N'curso_plan', N'es_obligatorio', N'1'),
    (N'seccion', N'estado', N'''BORRADOR'''),
    (N'solicitud_cambio', N'estado', N'''PENDIENTE''');
DECLARE @actual_columns TABLE (TableName sysname, ColumnName sysname, TypeSQL nvarchar(60), IsNullable bit, IsPrimary bit, IsIdentity bit);
INSERT INTO @actual_columns
SELECT t.name, c.name,
    CASE WHEN ty.name IN (N'varchar',N'char') THEN ty.name + N'(' + CONVERT(nvarchar(10),c.max_length) + N')'
         WHEN ty.name IN (N'nvarchar',N'nchar') THEN ty.name + N'(' + CONVERT(nvarchar(10),c.max_length / 2) + N')'
         WHEN ty.name IN (N'decimal',N'numeric') THEN ty.name + N'(' + CONVERT(nvarchar(10),c.precision) + N',' + CONVERT(nvarchar(10),c.scale) + N')'
         WHEN ty.name = N'time' THEN ty.name + N'(' + CONVERT(nvarchar(10),c.scale) + N')'
         ELSE ty.name END, c.is_nullable,
    CASE WHEN EXISTS (SELECT 1 FROM sys.indexes i JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
                      WHERE i.object_id=c.object_id AND ic.column_id=c.column_id AND i.is_primary_key=1) THEN 1 ELSE 0 END, c.is_identity
FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.columns c ON c.object_id=t.object_id JOIN sys.types ty ON ty.user_type_id=c.user_type_id
WHERE t.is_ms_shipped=0 AND s.name=N'dbo';
DECLARE @column_differences TABLE (TableName sysname, ColumnName sysname, ExpectedType nvarchar(60), ActualType nvarchar(60), ExpectedNullable bit, ActualNullable bit, ExpectedPK bit, ActualPK bit, IsIdentity bit);
INSERT INTO @column_differences
SELECT COALESCE(e.TableName,a.TableName),COALESCE(e.ColumnName,a.ColumnName),e.TypeSQL,a.TypeSQL,e.IsNullable,a.IsNullable,e.IsPrimary,a.IsPrimary,a.IsIdentity
FROM @expected_columns e FULL OUTER JOIN @actual_columns a ON a.TableName=e.TableName AND a.ColumnName=e.ColumnName
WHERE e.ColumnName IS NULL OR a.ColumnName IS NULL OR e.TypeSQL<>a.TypeSQL OR e.IsNullable<>a.IsNullable OR e.IsPrimary<>a.IsPrimary OR a.IsIdentity<>0;
DECLARE @actual_fk TABLE (TableName sysname, ColumnName sysname, ReferencedTable sysname, ReferencedColumn sysname, IsDisabled bit, IsNotTrusted bit, UpdateAction tinyint, DeleteAction tinyint);
INSERT INTO @actual_fk
SELECT t.name,c.name,rt.name,rc.name,f.is_disabled,f.is_not_trusted,f.update_referential_action,f.delete_referential_action
FROM sys.foreign_keys f JOIN sys.foreign_key_columns fc ON fc.constraint_object_id=f.object_id
JOIN sys.tables t ON t.object_id=fc.parent_object_id JOIN sys.tables rt ON rt.object_id=fc.referenced_object_id
JOIN sys.columns c ON c.object_id=t.object_id AND c.column_id=fc.parent_column_id
JOIN sys.columns rc ON rc.object_id=rt.object_id AND rc.column_id=fc.referenced_column_id
WHERE t.is_ms_shipped=0;
DECLARE @fk_differences TABLE (TableName sysname, ColumnName sysname, ExpectedTable sysname, ActualTable sysname, ExpectedColumn sysname, ActualColumn sysname);
INSERT INTO @fk_differences
SELECT COALESCE(e.TableName,a.TableName),COALESCE(e.ColumnName,a.ColumnName),e.ReferencedTable,a.ReferencedTable,e.ReferencedColumn,a.ReferencedColumn
FROM @expected_fk e FULL OUTER JOIN @actual_fk a ON a.TableName=e.TableName AND a.ColumnName=e.ColumnName
WHERE e.ColumnName IS NULL OR a.ColumnName IS NULL OR e.ReferencedTable<>a.ReferencedTable OR e.ReferencedColumn<>a.ReferencedColumn
   OR a.IsDisabled<>0 OR a.IsNotTrusted<>0 OR a.UpdateAction<>0 OR a.DeleteAction<>0;
SELECT CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(128)) AS ProductVersion,CAST(SERVERPROPERTY('Edition') AS nvarchar(128)) AS Edition,DB_NAME() AS ProjectDatabase;
SELECT N'Tablas' AS Metric,17 AS Expected,(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) AS Actual
UNION ALL SELECT N'Columnas',86,(SELECT COUNT(*) FROM @actual_columns)
UNION ALL SELECT N'PK',17,(SELECT COUNT(*) FROM sys.key_constraints WHERE type=N'PK' AND is_ms_shipped=0)
UNION ALL SELECT N'FK',24,(SELECT COUNT(*) FROM sys.foreign_keys WHERE is_ms_shipped=0)
UNION ALL SELECT N'UQ',16,(SELECT COUNT(*) FROM sys.key_constraints WHERE type=N'UQ' AND is_ms_shipped=0)
UNION ALL SELECT N'CHECK',18,(SELECT COUNT(*) FROM sys.check_constraints WHERE is_ms_shipped=0)
UNION ALL SELECT N'DEFAULT',3,(SELECT COUNT(*) FROM sys.default_constraints WHERE is_ms_shipped=0)
UNION ALL SELECT N'Indices unicos filtrados',4,(SELECT COUNT(*) FROM sys.indexes WHERE is_unique=1 AND has_filter=1 AND is_disabled=0 AND OBJECTPROPERTY(object_id,N'IsUserTable')=1);
SELECT * FROM @actual_columns ORDER BY TableName,ColumnName;
SELECT * FROM @actual_fk ORDER BY TableName,ColumnName;
SELECT OBJECT_NAME(parent_object_id) AS TableName,name AS ConstraintName,type_desc FROM sys.key_constraints WHERE is_ms_shipped=0 ORDER BY TableName,type_desc;
SELECT OBJECT_NAME(parent_object_id) AS TableName,name AS CheckName,definition,is_disabled,is_not_trusted FROM sys.check_constraints WHERE is_ms_shipped=0 ORDER BY TableName,name;
SELECT OBJECT_NAME(parent_object_id) AS TableName,COL_NAME(parent_object_id,parent_column_id) AS ColumnName,definition FROM sys.default_constraints WHERE is_ms_shipped=0 ORDER BY TableName,ColumnName;
SELECT OBJECT_NAME(object_id) AS TableName,name AS IndexName,is_unique,filter_definition FROM sys.indexes WHERE has_filter=1 AND OBJECTPROPERTY(object_id,N'IsUserTable')=1 ORDER BY TableName,name;
SELECT * FROM @column_differences;
SELECT * FROM @fk_differences;
IF EXISTS (SELECT 1 FROM @column_differences) OR EXISTS (SELECT 1 FROM @fk_differences)
    THROW 51002,N'Existen diferencias en columnas o relaciones respecto del documento actual.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)<>17 OR (SELECT COUNT(*) FROM @actual_columns)<>86
   OR (SELECT COUNT(*) FROM sys.key_constraints WHERE type=N'PK' AND is_ms_shipped=0)<>17
   OR (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_ms_shipped=0)<>24
   OR (SELECT COUNT(*) FROM sys.key_constraints WHERE type=N'UQ' AND is_ms_shipped=0)<>16
   OR (SELECT COUNT(*) FROM sys.check_constraints WHERE is_ms_shipped=0)<>18
   OR (SELECT COUNT(*) FROM sys.default_constraints WHERE is_ms_shipped=0)<>3
   OR (SELECT COUNT(*) FROM sys.indexes WHERE is_unique=1 AND has_filter=1 AND is_disabled=0 AND OBJECTPROPERTY(object_id,N'IsUserTable')=1)<>4
    THROW 51003,N'Los recuentos del esquema no coinciden con el diccionario.',1;
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE is_ms_shipped=0 AND (is_disabled=1 OR is_not_trusted=1))
    THROW 51004,N'Hay restricciones CHECK deshabilitadas o no confiables.',1;
IF EXISTS (SELECT 1 FROM sys.default_constraints d JOIN sys.columns c ON c.object_id=d.parent_object_id AND c.column_id=d.parent_column_id JOIN sys.types ty ON ty.user_type_id=c.user_type_id WHERE d.is_ms_shipped=0 AND ty.name=N'datetime')
    THROW 51005,N'Las fechas datetime deben proporcionarse explicitamente.',1;
IF EXISTS (SELECT 1 FROM @expected_defaults e WHERE NOT EXISTS (SELECT 1 FROM sys.default_constraints d JOIN sys.tables t ON t.object_id=d.parent_object_id JOIN sys.columns c ON c.object_id=d.parent_object_id AND c.column_id=d.parent_column_id WHERE t.name=e.TableName AND c.name=e.ColumnName AND REPLACE(REPLACE(d.definition,N'(',N''),N')',N'')=e.DefaultSQL))
    THROW 51006,N'Los valores DEFAULT no coinciden con el diccionario.',1;
PRINT N'ESTRUCTURA_Y_TIPOS_COINCIDEN; REVISAR_EXPRESIONES_CHECK_UQ_E_INDICES_Y_PROBAR_REGLAS_TRANSACCIONALES';
GO
