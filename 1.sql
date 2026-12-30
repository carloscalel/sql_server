USE [];
GO

CREATE OR ALTER PROCEDURE monitor.RegistrarTopologiaDesdeSondeo
    @ServidorObservado  nvarchar(128),
    @InstanciaObservada nvarchar(128) = NULL,
    @NombreNodo         nvarchar(128),
    @EsFci              bit,
    @VentanaMinutos     tinyint = 25,
    @ObservadoEn        datetimeoffset(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @SrvRaw        nvarchar(128) = LTRIM(RTRIM(@ServidorObservado)),
        @InstRaw       nvarchar(128) = LTRIM(RTRIM(COALESCE(@InstanciaObservada, N''))),
        @SlashPos      int,
        @SrvPart       nvarchar(128),
        @InstPart      nvarchar(128),
        @SrvNorm       nvarchar(128),
        @InstNorm      nvarchar(128),
        @NodoNorm      nvarchar(128) = UPPER(LTRIM(RTRIM(@NombreNodo))),
        @InstanciaId   int,
        @NombreCluster nvarchar(128) = NULL;

    -- 1. Separar SERVIDOR\INSTANCIA si viene con diagonal invertida
    SET @SlashPos = CHARINDEX(N'\', @SrvRaw);

    IF @SlashPos > 0
    BEGIN
        SET @SrvPart  = LEFT(@SrvRaw, @SlashPos - 1);
        SET @InstPart = CASE
                            WHEN @InstRaw = N'' THEN SUBSTRING(@SrvRaw, @SlashPos + 1, 128)
                            ELSE @InstRaw
                        END;
    END
    ELSE
    BEGIN
        SET @SrvPart  = @SrvRaw;
        SET @InstPart = @InstRaw;
    END;

    SET @SrvNorm  = UPPER(LTRIM(RTRIM(@SrvPart)));
    SET @InstNorm = UPPER(LTRIM(RTRIM(COALESCE(NULLIF(@InstPart, N''), N'MSSQLSERVER'))));

    -- 2. Resolver InstanciaId priorizando PROD frente a duplicados sin Entorno
    SELECT TOP (1)
        @InstanciaId = i.InstanciaId
    FROM monitor.Instancia AS i
    WHERE UPPER(LTRIM(RTRIM(i.Servidor))) = @SrvNorm
      AND UPPER(LTRIM(RTRIM(COALESCE(NULLIF(i.Instancia, N''), N'MSSQLSERVER')))) = @InstNorm
    ORDER BY
        CASE
            WHEN UPPER(LTRIM(RTRIM(COALESCE(i.Entorno, N'')))) = N'PROD' THEN 0
            WHEN NULLIF(LTRIM(RTRIM(i.Entorno)), N'') IS NOT NULL THEN 1
            ELSE 2
        END,
        i.InstanciaId DESC;

    IF @InstanciaId IS NULL
    BEGIN
        THROW 51201, N'No se encontró la instancia en monitor.Instancia para el sondeo recibido.', 1;
    END;

    -- 3. Si es FCI, resolver NombreCluster desde el catálogo de nodos/clústeres
    IF @EsFci = 1
    BEGIN
        SELECT TOP (1)
            @NombreCluster = c.NombreCluster
        FROM monitor.Nodo AS n
        INNER JOIN monitor.Cluster AS c
            ON c.ClusterId = n.ClusterId
        WHERE UPPER(LTRIM(RTRIM(n.NombreNodo))) = @NodoNorm
        ORDER BY n.NodoId DESC;

        IF @NombreCluster IS NULL
        BEGIN
            THROW 51202, N'Instancia FCI sin NombreCluster resuelto en catálogo para el nodo observado.', 1;
        END;
    END;

    -- 4. Delegar al SP canónico con los valores ya limpios y separados
    EXEC monitor.RegistrarObservacionTopologia
        @InstanciaId        = @InstanciaId,
        @ServidorObservado  = @SrvPart,
        @InstanciaObservada = @InstNorm,
        @NombreNodo         = @NombreNodo,
        @EsFci              = @EsFci,
        @NombreCluster      = @NombreCluster,
        @VentanaMinutos     = @VentanaMinutos,
        @ObservadoEn        = @ObservadoEn;
END;
GO


USE [];
GO

-- Opción A: enviando SERVIDOR\INSTANCIA en @ServidorObservado
EXEC monitor.RegistrarTopologiaDesdeSondeo
    @ServidorObservado  = N'ALBANY\TOPEKA',
    @InstanciaObservada = N'TOPEKA', -- o NULL
    @NombreNodo         = N'MARTINIQUE',
    @EsFci              = 1;

-- Opción B: enviando host e instancia por separado
EXEC monitor.RegistrarTopologiaDesdeSondeo
    @ServidorObservado  = N'ALBANY',
    @InstanciaObservada = N'TOPEKA',
    @NombreNodo         = N'MARTINIQUE',
    @EsFci              = 1;
