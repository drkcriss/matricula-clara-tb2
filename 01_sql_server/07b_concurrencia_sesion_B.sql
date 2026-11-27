-- Matrícula Clara | TB2 | Caso CP03 con dos sesiones reales | SESIÓN B
-- Se ejecuta 2 segundos después de iniciar la sesión A, desde otra conexión.
-- Intenta la misma vacante de la sección de prueba ZC1 para el segundo estudiante.
-- Resultado esperado: queda en espera hasta que A confirma y entonces recibe el error 52013 (sin vacantes).
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
DECLARE @inicio DATETIME2 = SYSDATETIME();

PRINT CONCAT(N'B ', CONVERT(VARCHAR(12), @inicio, 114), N' | intenta matricularse en la misma sección');

BEGIN TRY
    EXEC dbo.usp_matricular_curso @id_estudiante = 900002, @id_seccion = 900001,
                                  @id_plan_estudio = 2, @fecha_operacion = '2026-08-20T09:00:02';
    PRINT CONCAT(N'B ', CONVERT(VARCHAR(12), SYSDATETIME(), 114), N' | se matriculó: RESULTADO NO ESPERADO');
END TRY
BEGIN CATCH
    PRINT CONCAT(N'B ', CONVERT(VARCHAR(12), SYSDATETIME(), 114), N' | esperó ', DATEDIFF(MILLISECOND, @inicio, SYSDATETIME()),
                 N' ms y recibió el error ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
GO
