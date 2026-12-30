USE [];
GO

-- 1. Verificar CALEL y su entorno en monitor.Instancia
SELECT *
FROM monitor.Instancia
WHERE UPPER(LTRIM(RTRIM(Servidor))) = N'CALEL';

-- 2. Verificar si CALEL tiene clúster/nodo en monitor.NodoInstancia
SELECT TOP (5)
    ni.InstanciaId,
    c.NombreCluster,
    n.NombreNodo,
    ni.ObservadoEnLocal
FROM monitor.NodoInstancia ni
LEFT JOIN monitor.Cluster c ON c.ClusterId = ni.ClusterId
LEFT JOIN monitor.Nodo n    ON n.NodoId = ni.NodoId
WHERE ni.InstanciaId = (
    SELECT TOP (1) InstanciaId
    FROM monitor.Instancia
    WHERE UPPER(LTRIM(RTRIM(Servidor))) = N'CALEL'
)
ORDER BY ni.ObservadoEn DESC;



USE [];
GO

UPDATE monitor.Instancia
SET Entorno = N'Pruebas'
WHERE InstanciaId = 1
  AND Servidor = N'CALEL';
GO




USE [];
GO

-- A) Nodos sin clúster o duplicados por normalización
SELECT UPPER(LTRIM(RTRIM(NombreNodo))) AS NodoNorm,
       COUNT(*) AS TotalFilas,
       COUNT(DISTINCT ClusterId) AS ClustersDistintos
FROM monitor.Nodo
GROUP BY UPPER(LTRIM(RTRIM(NombreNodo)))
HAVING COUNT(*) > 1 OR MAX(CASE WHEN ClusterId IS NULL THEN 1 ELSE 0 END) = 1;

-- B) Instancias en monitor.Instancia con duplicados potenciales (ej. pruebas sin Entorno vs PROD)
SELECT UPPER(LTRIM(RTRIM(Servidor))) AS ServidorNorm,
       UPPER(LTRIM(RTRIM(COALESCE(NULLIF(Instancia, N''), N'MSSQLSERVER')))) AS InstanciaNorm,
       COUNT(*) AS Filas,
       STRING_AGG(CONCAT(InstanciaId, ':', COALESCE(Entorno, N'NULL')), N', ') AS Detalle
FROM monitor.Instancia
GROUP BY UPPER(LTRIM(RTRIM(Servidor))),
         UPPER(LTRIM(RTRIM(COALESCE(NULLIF(Instancia, N''), N'MSSQLSERVER'))))
HAVING COUNT(*) > 1;

-- C) Últimas observaciones de NodoInstancia vs restricción de tipo
SELECT TOP (50)
       ni.InstanciaId,
       i.Servidor,
       i.Instancia,
       n.NombreNodo,
       c.NombreCluster,
       ni.EsFci,
       ni.ClusterId,
       ni.ClusterBaseId,
       ni.NodoAnteriorId,
       ni.ObservadoEn
FROM monitor.NodoInstancia AS ni
JOIN monitor.Instancia AS i ON i.InstanciaId = ni.InstanciaId
LEFT JOIN monitor.Nodo AS n ON n.NodoId = ni.NodoId
LEFT JOIN monitor.Cluster AS c ON c.ClusterId = ni.ClusterId
ORDER BY ni.ObservadoEn DESC;

