USE [];
GO

SET NOCOUNT ON;

DECLARE @AhoraUtc       datetime2(7) = SYSUTCDATETIME();
DECLARE @Corte3d        datetime2(7) = DATEADD(DAY, -3, @AhoraUtc);
DECLARE @BatchSize      int          = 2000;
DECLARE @MaxLotes       int          = 250;
DECLARE @LoteActual     int          = 0;
DECLARE @Rows           int          = 1;
DECLARE @TotalEliminado bigint       = 0;

-- 1. Conteo previo (solo lectura)
SELECT COUNT(*) AS CandidatasNotificaciones
FROM dbo.Notificaciones AS n
WHERE n.FechaCreacion < @Corte3d
  AND UPPER(LTRIM(RTRIM(ISNULL(n.Estado, N'')))) NOT IN (N'PENDIENTE', N'PROCESANDO')
  AND UPPER(LTRIM(RTRIM(ISNULL(n.Estado, N'')))) NOT LIKE N'%ERROR%'
  AND NOT EXISTS (
      SELECT 1
      FROM monitor.Procesamiento AS p
      WHERE p.NotificacionId = n.Id
        AND (
            p.Estado = N'Error'
            OR p.MotivoError IS NOT NULL
            OR (p.Estado = N'Procesando' AND p.ClaimExpiresAt > @AhoraUtc)
        )
  );

-- 2. Drenaje por lotes (solo dbo.Notificaciones)
WHILE @Rows > 0 AND @LoteActual < @MaxLotes
BEGIN
    DELETE TOP (@BatchSize)
    FROM n
    FROM dbo.Notificaciones AS n
    WHERE n.FechaCreacion < @Corte3d
      AND UPPER(LTRIM(RTRIM(ISNULL(n.Estado, N'')))) NOT IN (N'PENDIENTE', N'PROCESANDO')
      AND UPPER(LTRIM(RTRIM(ISNULL(n.Estado, N'')))) NOT LIKE N'%ERROR%'
      AND NOT EXISTS (
          SELECT 1
          FROM monitor.Procesamiento AS p
          WHERE p.NotificacionId = n.Id
            AND (
                p.Estado = N'Error'
                OR p.MotivoError IS NOT NULL
                OR (p.Estado = N'Procesando' AND p.ClaimExpiresAt > @AhoraUtc)
            )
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
