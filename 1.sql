USE [];
GO

SET NOCOUNT ON;

DECLARE @AhoraUtc       datetime2(0) = SYSUTCDATETIME();
DECLARE @Cutoff3d       datetime2(0) = DATEADD(DAY, -3,  @AhoraUtc);
DECLARE @Cutoff30d      datetime2(0) = DATEADD(DAY, -30, @AhoraUtc);
DECLARE @OrigenObjetivo varchar(100) = NULL; -- opcional: ej. N'MONITOR_CONSULTAS_ACUMULADAS'
DECLARE @BatchSize      int          = 2000;
DECLARE @MaxLotes       int          = 250;
DECLARE @LoteActual     int          = 0;
DECLARE @Rows           int          = 1;
DECLARE @TotalEliminado bigint       = 0;

-- 1. Conteo previo con tus 2 ventanas (3 días normal / 30 días pendientes y errores)
SELECT COUNT(*) AS CandidatasNotificaciones
FROM [dbo].[Notificaciones]
WHERE (@OrigenObjetivo IS NULL OR OrigenProceso = @OrigenObjetivo)
  AND (
      -- Historial normal > 3 días (excluye pendientes, procesando y errores)
      (FechaCreacion < @Cutoff3d
       AND UPPER(Estado) NOT IN (N'PENDIENTE', N'PROCESANDO')
       AND UPPER(Estado) NOT LIKE N'%ERROR%')
      OR
      -- Pendientes / procesando / errores que ya superaron el techo de 30 días
      (FechaCreacion < @Cutoff30d)
  );

-- 2. Drenaje por lotes (solo dbo.Notificaciones)
WHILE @Rows > 0 AND @LoteActual < @MaxLotes
BEGIN
    DELETE TOP (@BatchSize)
    FROM [dbo].[Notificaciones]
    WHERE (@OrigenObjetivo IS NULL OR OrigenProceso = @OrigenObjetivo)
      AND (
          (FechaCreacion < @Cutoff3d
           AND UPPER(Estado) NOT IN (N'PENDIENTE', N'PROCESANDO')
           AND UPPER(Estado) NOT LIKE N'%ERROR%')
          OR
          (FechaCreacion < @Cutoff30d)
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
