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
