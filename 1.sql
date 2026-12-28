USE [];
GO

DECLARE @i int = 1;
DECLARE @Tandas int = 5; -- Ajusta según el tiempo que quieras dedicar en esta ventana

WHILE @i <= @Tandas
BEGIN
    EXEC dbo.PurgarIntegral
        @RetencionMonitorDias = 30,
        @RetencionNotiCompletadoHoras = 72,
        @BatchSize = 2000,
        @DelayMs = 250,
        @LockTimeoutMs = 5000,
        @DryRun = 0;

    SET @i += 1;
END;
GO

SELECT TOP (10)
    PurgaId,
    FechaInicioUtc,
    FechaFinUtc,
    DuracionMs,
    ModoDryRun,
    Resultado,
    MensajeError
FROM monitor.PurgaBitacora
ORDER BY PurgaId DESC;
GO
