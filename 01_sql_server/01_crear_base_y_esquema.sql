-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 01: base de desarrollo y esquema relacional en Microsoft SQL Server.
-- Crea la base MatriculaClara_TB2_Dev (separada de matriculaclara_tb1_prueba, que se conserva como evidencia del TB1)
-- y las mismas 17 tablas del TB1: 86 columnas, 17 PK, 24 FK, 16 UNIQUE, 18 CHECK, 3 DEFAULT y 4 índices únicos filtrados.
-- El DDL de las tablas es idéntico al entregado en el TB1 (lo deriva 03_fuentes/derivar_esquema_tb1.py).
-- Orden de ejecución: 01 esquema, 02 verificación, 03 carga, 04 verificación de datos, 05 objetos, 06 optimización.
USE master;
GO
IF DB_ID(N'MatriculaClara_TB2_Dev') IS NULL
    CREATE DATABASE MatriculaClara_TB2_Dev;
GO
USE MatriculaClara_TB2_Dev;
GO
IF @@TRANCOUNT <> 0
BEGIN
    RAISERROR(N'Ejecutar desde una conexion nueva sin transacciones previas.',16,1);
    RETURN;
END;
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME() <> N'MatriculaClara_TB2_Dev'
    THROW 51000, N'El script solo admite MatriculaClara_TB2_Dev.', 1;
IF EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0)
    THROW 51001, N'La base debe estar vacia. Se conserva cualquier objeto o dato previo.', 1;
BEGIN TRY
    BEGIN TRANSACTION;

    CREATE TABLE [dbo].[carrera] (
        [id_carrera] INT NOT NULL,
        [codigo] VARCHAR(15) NOT NULL,
        [nombre] NVARCHAR(120) NOT NULL,
        CONSTRAINT [pk_carrera] PRIMARY KEY ([id_carrera]),
        CONSTRAINT [uq_carrera_1] UNIQUE ([codigo])
    );

    CREATE TABLE [dbo].[plan_estudio] (
        [id_plan_estudio] INT NOT NULL,
        [id_carrera] INT NOT NULL,
        [version] VARCHAR(20) NOT NULL,
        [fecha_vigencia] DATE NOT NULL,
        CONSTRAINT [pk_plan_estudio] PRIMARY KEY ([id_plan_estudio]),
        CONSTRAINT [uq_plan_estudio_1] UNIQUE ([id_carrera], [version])
    );

    CREATE TABLE [dbo].[curso] (
        [id_curso] INT NOT NULL,
        [codigo] VARCHAR(20) NOT NULL,
        [nombre] NVARCHAR(150) NOT NULL,
        [creditos] DECIMAL(4,1) NOT NULL,
        CONSTRAINT [pk_curso] PRIMARY KEY ([id_curso]),
        CONSTRAINT [uq_curso_1] UNIQUE ([codigo]),
        CONSTRAINT [ck_curso_creditos_positivos] CHECK (creditos > 0)
    );

    CREATE TABLE [dbo].[curso_plan] (
        [id_curso_plan] INT NOT NULL,
        [id_plan_estudio] INT NOT NULL,
        [id_curso] INT NOT NULL,
        [ciclo_sugerido] TINYINT NOT NULL,
        [es_obligatorio] BIT NOT NULL CONSTRAINT [df_curso_plan_es_obligatorio] DEFAULT (1),
        CONSTRAINT [pk_curso_plan] PRIMARY KEY ([id_curso_plan]),
        CONSTRAINT [uq_curso_plan_1] UNIQUE ([id_plan_estudio], [id_curso]),
        CONSTRAINT [ck_curso_plan_ciclo_positivo] CHECK (ciclo_sugerido > 0)
    );

    CREATE TABLE [dbo].[prerrequisito] (
        [id_prerrequisito] INT NOT NULL,
        [id_curso_plan_objetivo] INT NOT NULL,
        [id_curso_plan_requerido] INT NOT NULL,
        CONSTRAINT [pk_prerrequisito] PRIMARY KEY ([id_prerrequisito]),
        CONSTRAINT [uq_prerrequisito_1] UNIQUE ([id_curso_plan_objetivo], [id_curso_plan_requerido]),
        CONSTRAINT [ck_prerrequisito_sin_autorreferencia] CHECK (id_curso_plan_objetivo <> id_curso_plan_requerido)
    );

    CREATE TABLE [dbo].[estudiante] (
        [id_estudiante] INT NOT NULL,
        [codigo] VARCHAR(20) NOT NULL,
        [nombres] NVARCHAR(80) NOT NULL,
        [apellidos] NVARCHAR(100) NOT NULL,
        [correo] NVARCHAR(254) NOT NULL,
        CONSTRAINT [pk_estudiante] PRIMARY KEY ([id_estudiante]),
        CONSTRAINT [uq_estudiante_1] UNIQUE ([codigo]),
        CONSTRAINT [uq_estudiante_2] UNIQUE ([correo])
    );

    CREATE TABLE [dbo].[antecedente_academico] (
        [id_antecedente_academico] INT NOT NULL,
        [id_estudiante] INT NOT NULL,
        [id_curso] INT NOT NULL,
        [fecha_aprobacion] DATE NOT NULL,
        [referencia_validacion] NVARCHAR(150) NOT NULL,
        CONSTRAINT [pk_antecedente_academico] PRIMARY KEY ([id_antecedente_academico]),
        CONSTRAINT [uq_antecedente_academico_1] UNIQUE ([id_estudiante], [id_curso])
    );

    CREATE TABLE [dbo].[periodo_academico] (
        [id_periodo_academico] INT NOT NULL,
        [codigo] VARCHAR(20) NOT NULL,
        [fecha_inicio_clases] DATE NOT NULL,
        [fecha_fin_clases] DATE NOT NULL,
        [inicio_matricula] DATETIME NOT NULL,
        [fin_matricula] DATETIME NOT NULL,
        [inicio_cambio] DATETIME NOT NULL,
        [fin_cambio] DATETIME NOT NULL,
        [limite_creditos] DECIMAL(4,1) NOT NULL,
        CONSTRAINT [pk_periodo_academico] PRIMARY KEY ([id_periodo_academico]),
        CONSTRAINT [uq_periodo_academico_1] UNIQUE ([codigo]),
        CONSTRAINT [ck_periodo_academico_orden_clases] CHECK (fecha_inicio_clases <= fecha_fin_clases),
        CONSTRAINT [ck_periodo_academico_orden_matricula] CHECK (inicio_matricula < fin_matricula),
        CONSTRAINT [ck_periodo_academico_orden_cambio] CHECK (inicio_cambio < fin_cambio),
        CONSTRAINT [ck_periodo_academico_creditos_positivos] CHECK (limite_creditos > 0)
    );

    CREATE TABLE [dbo].[gestor_matricula] (
        [id_gestor_matricula] INT NOT NULL,
        [codigo] VARCHAR(20) NOT NULL,
        [nombres] NVARCHAR(80) NOT NULL,
        [apellidos] NVARCHAR(100) NOT NULL,
        CONSTRAINT [pk_gestor_matricula] PRIMARY KEY ([id_gestor_matricula]),
        CONSTRAINT [uq_gestor_matricula_1] UNIQUE ([codigo])
    );

    CREATE TABLE [dbo].[seccion] (
        [id_seccion] INT NOT NULL,
        [id_curso] INT NOT NULL,
        [id_periodo_academico] INT NOT NULL,
        [codigo] VARCHAR(20) NOT NULL,
        [capacidad] SMALLINT NOT NULL,
        [tipo_dictado] VARCHAR(12) NOT NULL,
        [estado] VARCHAR(10) NOT NULL CONSTRAINT [df_seccion_estado] DEFAULT ('BORRADOR'),
        [id_gestor_matricula] INT NOT NULL,
        CONSTRAINT [pk_seccion] PRIMARY KEY ([id_seccion]),
        CONSTRAINT [uq_seccion_1] UNIQUE ([id_curso], [id_periodo_academico], [codigo]),
        CONSTRAINT [ck_seccion_capacidad_positiva] CHECK (capacidad > 0),
        CONSTRAINT [ck_seccion_tipo_valido] CHECK (tipo_dictado IN ('SINCRONA','ASINCRONA','MIXTA')),
        CONSTRAINT [ck_seccion_estado_valido] CHECK (estado IN ('BORRADOR','ABIERTA','CERRADA'))
    );

    CREATE TABLE [dbo].[bloque_horario] (
        [id_bloque_horario] INT NOT NULL,
        [id_seccion] INT NOT NULL,
        [dia_semana] TINYINT NOT NULL,
        [hora_inicio] TIME(0) NOT NULL,
        [hora_fin] TIME(0) NOT NULL,
        CONSTRAINT [pk_bloque_horario] PRIMARY KEY ([id_bloque_horario]),
        CONSTRAINT [uq_bloque_horario_1] UNIQUE ([id_seccion], [dia_semana], [hora_inicio], [hora_fin]),
        CONSTRAINT [ck_bloque_horario_dia_valido] CHECK (dia_semana BETWEEN 1 AND 7),
        CONSTRAINT [ck_bloque_horario_orden_horas] CHECK (hora_inicio < hora_fin)
    );

    CREATE TABLE [dbo].[docente] (
        [id_docente] INT NOT NULL,
        [codigo] VARCHAR(20) NOT NULL,
        [nombres] NVARCHAR(80) NOT NULL,
        [apellidos] NVARCHAR(100) NOT NULL,
        CONSTRAINT [pk_docente] PRIMARY KEY ([id_docente]),
        CONSTRAINT [uq_docente_1] UNIQUE ([codigo])
    );

    CREATE TABLE [dbo].[asignacion_docente] (
        [id_asignacion_docente] INT NOT NULL,
        [id_docente] INT NOT NULL,
        [id_seccion] INT NOT NULL,
        CONSTRAINT [pk_asignacion_docente] PRIMARY KEY ([id_asignacion_docente]),
        CONSTRAINT [uq_asignacion_docente_1] UNIQUE ([id_docente], [id_seccion])
    );

    CREATE TABLE [dbo].[matricula] (
        [id_matricula] INT NOT NULL,
        [id_estudiante] INT NOT NULL,
        [id_periodo_academico] INT NOT NULL,
        [id_plan_estudio] INT NOT NULL,
        [fecha_registro] DATETIME NOT NULL,
        CONSTRAINT [pk_matricula] PRIMARY KEY ([id_matricula]),
        CONSTRAINT [uq_matricula_1] UNIQUE ([id_estudiante], [id_periodo_academico])
    );

    CREATE TABLE [dbo].[detalle_matricula] (
        [id_detalle_matricula] INT NOT NULL,
        [id_matricula] INT NOT NULL,
        [id_curso] INT NOT NULL,
        [fecha_registro] DATETIME NOT NULL,
        CONSTRAINT [pk_detalle_matricula] PRIMARY KEY ([id_detalle_matricula]),
        CONSTRAINT [uq_detalle_matricula_1] UNIQUE ([id_matricula], [id_curso])
    );

    CREATE TABLE [dbo].[inscripcion_seccion] (
        [id_inscripcion_seccion] INT NOT NULL,
        [id_detalle_matricula] INT NOT NULL,
        [id_seccion] INT NOT NULL,
        [id_solicitud_cambio] INT NULL,
        [fecha_inicio] DATETIME NOT NULL,
        [fecha_fin] DATETIME NULL,
        CONSTRAINT [pk_inscripcion_seccion] PRIMARY KEY ([id_inscripcion_seccion]),
        CONSTRAINT [ck_inscripcion_seccion_intervalo_valido] CHECK (fecha_fin IS NULL OR fecha_inicio < fecha_fin)
    );

    CREATE TABLE [dbo].[solicitud_cambio] (
        [id_solicitud_cambio] INT NOT NULL,
        [id_inscripcion_seccion_origen] INT NOT NULL,
        [id_seccion_destino] INT NOT NULL,
        [fecha_solicitud] DATETIME NOT NULL,
        [motivo] NVARCHAR(500) NOT NULL,
        [estado] VARCHAR(10) NOT NULL CONSTRAINT [df_solicitud_cambio_estado] DEFAULT ('PENDIENTE'),
        [fecha_resolucion] DATETIME NULL,
        [motivo_resolucion] NVARCHAR(500) NULL,
        [id_gestor_matricula] INT NULL,
        CONSTRAINT [pk_solicitud_cambio] PRIMARY KEY ([id_solicitud_cambio]),
        CONSTRAINT [ck_solicitud_cambio_estado_valido] CHECK (estado IN ('PENDIENTE','APROBADA','RECHAZADA','CANCELADA')),
        CONSTRAINT [ck_solicitud_cambio_resolucion_coherente] CHECK ((estado = 'PENDIENTE' AND fecha_resolucion IS NULL AND motivo_resolucion IS NULL) OR (estado <> 'PENDIENTE' AND fecha_resolucion IS NOT NULL AND fecha_resolucion >= fecha_solicitud)),
        CONSTRAINT [ck_solicitud_cambio_rechazo_motivado] CHECK (estado <> 'RECHAZADA' OR (motivo_resolucion IS NOT NULL AND LEN(LTRIM(RTRIM(motivo_resolucion))) > 0)),
        CONSTRAINT [ck_solicitud_cambio_motivo_no_vacio] CHECK (LEN(LTRIM(RTRIM(motivo))) > 0),
        CONSTRAINT [ck_solicitud_cambio_responsable_coherente] CHECK ((estado IN ('APROBADA','RECHAZADA') AND id_gestor_matricula IS NOT NULL) OR (estado IN ('PENDIENTE','CANCELADA') AND id_gestor_matricula IS NULL))
    );

    ALTER TABLE [dbo].[plan_estudio] WITH CHECK
        ADD CONSTRAINT [fk_plan_estudio_id_carrera] FOREIGN KEY ([id_carrera])
        REFERENCES [dbo].[carrera] ([id_carrera]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[curso_plan] WITH CHECK
        ADD CONSTRAINT [fk_curso_plan_id_plan_estudio] FOREIGN KEY ([id_plan_estudio])
        REFERENCES [dbo].[plan_estudio] ([id_plan_estudio]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[curso_plan] WITH CHECK
        ADD CONSTRAINT [fk_curso_plan_id_curso] FOREIGN KEY ([id_curso])
        REFERENCES [dbo].[curso] ([id_curso]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[prerrequisito] WITH CHECK
        ADD CONSTRAINT [fk_prerrequisito_id_curso_plan_objetivo] FOREIGN KEY ([id_curso_plan_objetivo])
        REFERENCES [dbo].[curso_plan] ([id_curso_plan]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[prerrequisito] WITH CHECK
        ADD CONSTRAINT [fk_prerrequisito_id_curso_plan_requerido] FOREIGN KEY ([id_curso_plan_requerido])
        REFERENCES [dbo].[curso_plan] ([id_curso_plan]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[antecedente_academico] WITH CHECK
        ADD CONSTRAINT [fk_antecedente_academico_id_estudiante] FOREIGN KEY ([id_estudiante])
        REFERENCES [dbo].[estudiante] ([id_estudiante]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[antecedente_academico] WITH CHECK
        ADD CONSTRAINT [fk_antecedente_academico_id_curso] FOREIGN KEY ([id_curso])
        REFERENCES [dbo].[curso] ([id_curso]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[seccion] WITH CHECK
        ADD CONSTRAINT [fk_seccion_id_curso] FOREIGN KEY ([id_curso])
        REFERENCES [dbo].[curso] ([id_curso]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[seccion] WITH CHECK
        ADD CONSTRAINT [fk_seccion_id_periodo_academico] FOREIGN KEY ([id_periodo_academico])
        REFERENCES [dbo].[periodo_academico] ([id_periodo_academico]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[seccion] WITH CHECK
        ADD CONSTRAINT [fk_seccion_id_gestor_matricula] FOREIGN KEY ([id_gestor_matricula])
        REFERENCES [dbo].[gestor_matricula] ([id_gestor_matricula]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[bloque_horario] WITH CHECK
        ADD CONSTRAINT [fk_bloque_horario_id_seccion] FOREIGN KEY ([id_seccion])
        REFERENCES [dbo].[seccion] ([id_seccion]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[asignacion_docente] WITH CHECK
        ADD CONSTRAINT [fk_asignacion_docente_id_docente] FOREIGN KEY ([id_docente])
        REFERENCES [dbo].[docente] ([id_docente]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[asignacion_docente] WITH CHECK
        ADD CONSTRAINT [fk_asignacion_docente_id_seccion] FOREIGN KEY ([id_seccion])
        REFERENCES [dbo].[seccion] ([id_seccion]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[matricula] WITH CHECK
        ADD CONSTRAINT [fk_matricula_id_estudiante] FOREIGN KEY ([id_estudiante])
        REFERENCES [dbo].[estudiante] ([id_estudiante]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[matricula] WITH CHECK
        ADD CONSTRAINT [fk_matricula_id_periodo_academico] FOREIGN KEY ([id_periodo_academico])
        REFERENCES [dbo].[periodo_academico] ([id_periodo_academico]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[matricula] WITH CHECK
        ADD CONSTRAINT [fk_matricula_id_plan_estudio] FOREIGN KEY ([id_plan_estudio])
        REFERENCES [dbo].[plan_estudio] ([id_plan_estudio]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[detalle_matricula] WITH CHECK
        ADD CONSTRAINT [fk_detalle_matricula_id_matricula] FOREIGN KEY ([id_matricula])
        REFERENCES [dbo].[matricula] ([id_matricula]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[detalle_matricula] WITH CHECK
        ADD CONSTRAINT [fk_detalle_matricula_id_curso] FOREIGN KEY ([id_curso])
        REFERENCES [dbo].[curso] ([id_curso]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[inscripcion_seccion] WITH CHECK
        ADD CONSTRAINT [fk_inscripcion_seccion_id_detalle_matricula] FOREIGN KEY ([id_detalle_matricula])
        REFERENCES [dbo].[detalle_matricula] ([id_detalle_matricula]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[inscripcion_seccion] WITH CHECK
        ADD CONSTRAINT [fk_inscripcion_seccion_id_seccion] FOREIGN KEY ([id_seccion])
        REFERENCES [dbo].[seccion] ([id_seccion]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[inscripcion_seccion] WITH CHECK
        ADD CONSTRAINT [fk_inscripcion_seccion_id_solicitud_cambio] FOREIGN KEY ([id_solicitud_cambio])
        REFERENCES [dbo].[solicitud_cambio] ([id_solicitud_cambio]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[solicitud_cambio] WITH CHECK
        ADD CONSTRAINT [fk_solicitud_cambio_id_inscripcion_seccion_origen] FOREIGN KEY ([id_inscripcion_seccion_origen])
        REFERENCES [dbo].[inscripcion_seccion] ([id_inscripcion_seccion]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[solicitud_cambio] WITH CHECK
        ADD CONSTRAINT [fk_solicitud_cambio_id_seccion_destino] FOREIGN KEY ([id_seccion_destino])
        REFERENCES [dbo].[seccion] ([id_seccion]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    ALTER TABLE [dbo].[solicitud_cambio] WITH CHECK
        ADD CONSTRAINT [fk_solicitud_cambio_id_gestor_matricula] FOREIGN KEY ([id_gestor_matricula])
        REFERENCES [dbo].[gestor_matricula] ([id_gestor_matricula]) ON UPDATE NO ACTION ON DELETE NO ACTION;

    CREATE UNIQUE INDEX [ux_inscripcion_seccion_vigente] ON [dbo].[inscripcion_seccion] ([id_detalle_matricula])
        WHERE fecha_fin IS NULL;

    CREATE UNIQUE INDEX [ux_inscripcion_seccion_solicitud] ON [dbo].[inscripcion_seccion] ([id_solicitud_cambio])
        WHERE id_solicitud_cambio IS NOT NULL;

    CREATE UNIQUE INDEX [ux_inscripcion_seccion_inicial] ON [dbo].[inscripcion_seccion] ([id_detalle_matricula])
        WHERE id_solicitud_cambio IS NULL;

    CREATE UNIQUE INDEX [ux_solicitud_cambio_pendiente] ON [dbo].[solicitud_cambio] ([id_inscripcion_seccion_origen])
        WHERE estado = 'PENDIENTE';

    COMMIT TRANSACTION;
    PRINT N'ESQUEMA_CREADO_EN_BASE_AUTORIZADA';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
