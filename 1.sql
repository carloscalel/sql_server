USE [];
GO

SET NOCOUNT ON;

DECLARE @Cutoff30d      datetime2(0) = DATEADD(DAY, -30, SYSUTCDATETIME());
DECLARE @CutoffErrores  datetime2(0) = DATEADD(DAY, -90, SYSUTCDATETIME()); -- tope para no dejar errores viejos eternos
DECLARE @OrigenObjetivo varchar(100) = NULL; -- opcional: ej. N'MONITOR_CONSULTAS_ACUMULADAS'
DECLARE @BatchSize      int          = 2000;
DECLARE @MaxLotes       int          = 250;
DECLARE @LoteActual     int          = 0;
DECLARE @Rows           int          = 1;
DECLARE @TotalEliminado bigint       = 0;

-- 1. Conteo previo solo de candidatas en dbo.Notificaciones
SELECT COUNT(*) AS CandidatasNotificaciones
FROM [dbo].[Notificaciones]
WHERE FechaCreacion < @Cutoff30d
  AND (@OrigenObjetivo IS NULL OR OrigenProceso = @OrigenObjetivo)
  AND Estado NOT IN (N'PENDIENTE', N'PROCESANDO')
  AND NOT (
      Estado LIKE N'%ERROR%'
      AND FechaCreacion >= @CutoffErrores
  );

-- 2. Drenaje por lotes (solo dbo.Notificaciones)
WHILE @Rows > 0 AND @LoteActual < @MaxLotes
BEGIN
    DELETE TOP (@BatchSize)
    FROM [dbo].[Notificaciones]
    WHERE FechaCreacion < @Cutoff30d
      AND (@OrigenObjetivo IS NULL OR OrigenProceso = @OrigenObjetivo)
      AND Estado NOT IN (N'PENDIENTE', N'PROCESANDO')
      AND NOT (
          Estado LIKE N'%ERROR%'
          AND FechaCreacion >= @CutoffErrores
      );

    SET @Rows = @@ROWCOUNT;
    SET @TotalEliminado += @Rows;
    SET @LoteActual += 1;

    IF @Rows > 0
        WAITFOR DELAY '00:00:00.250';
END;

SELECT
    @LoteActual     AS LotesEjecutados,
    @TotalEliminado AS NotificacionesEliminadas,
    CASE WHEN @Rows > 0 THEN 1 ELSE 0 END AS QuedanPendientesEnVentana;
GO
