-- Matrícula Clara | TB2 | Caso CP03 con dos sesiones reales | SESIÓN A
-- Toma la única vacante de la sección de prueba ZC1 y mantiene su transacción abierta 8 segundos antes de confirmar.
-- Mientras tanto, la sesión B (07b_concurrencia_sesion_B.sql) intenta la misma vacante desde otra conexión.
-- Requisito: haber ejecutado 07b_concurrencia_preparar.sql.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
IF ISNULL(dbo.fn_vacantes_seccion(900001), 0) <> 1
BEGIN
    RAISERROR(N'Precondición no cumplida: la sección de prueba debe existir y tener exactamente 1 vacante.', 16, 1);
    RETURN;
END

PRINT CONCAT(N'A ', CONVERT(VARCHAR(12), SYSDATETIME(), 114), N' | vacantes de la sección ZC1 antes de empezar = ', dbo.fn_vacantes_seccion(900001));

BEGIN TRANSACTION;
    EXEC dbo.usp_matricular_curso @id_estudiante = 900001, @id_seccion = 900001,
                                  @id_plan_estudio = 2, @fecha_operacion = '2026-08-20T09:00:00';
    PRINT CONCAT(N'A ', CONVERT(VARCHAR(12), SYSDATETIME(), 114), N' | tomó la última vacante; mantiene la transacción abierta 8 s (la fila de la sección sigue bloqueada)');
    WAITFOR DELAY '00:00:08';
COMMIT TRANSACTION;

PRINT CONCAT(N'A ', CONVERT(VARCHAR(12), SYSDATETIME(), 114), N' | COMMIT: matrícula confirmada');
GO
