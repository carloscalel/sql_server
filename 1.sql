USE [adminDB];
GO

-- IDs duplicados sin Entorno (ajusta el filtro si quieres acotar a un servidor)
WITH Duplicados AS (
    SELECT InstanciaId,
           Servidor,
           Instancia,
           Entorno,
           ROW_NUMBER() OVER (
               PARTITION BY UPPER(LTRIM(RTRIM(Servidor))),
                            UPPER(LTRIM(RTRIM(COALESCE(NULLIF(Instancia, N''), N'MSSQLSERVER'))))
               ORDER BY CASE WHEN UPPER(LTRIM(RTRIM(COALESCE(Entorno, N'')))) = N'PROD' THEN 0
                             WHEN Entorno IS NOT NULL THEN 1 ELSE 2 END,
                        InstanciaId DESC
           ) AS rn
    FROM monitor.Instancia
)
SELECT d.InstanciaId,
       d.Servidor,
       d.Instancia,
       d.Entorno,
       (SELECT COUNT(*) FROM monitor.Captura c WHERE c.InstanciaId = d.InstanciaId) AS Capturas,
       (SELECT COUNT(*) FROM monitor.NodoInstancia ni WHERE ni.InstanciaId = d.InstanciaId) AS NodoInstancia
FROM Duplicados d
WHERE d.rn > 1
  AND d.Entorno IS NULL;
