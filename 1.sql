UPDATE captured
SET SqlText = CASE
        WHEN statement.StatementText IS NULL THEN NULL
        ELSE (
            -- Quita 0x0000 y caracteres de control < 32 no validos en XML 1.0; conserva TAB (9), LF (10) y CR (13).
            SELECT CAST((
                SELECT CASE
                           WHEN UNICODE(SUBSTRING(src.Txt, n.Pos, 1)) < 32
                                AND UNICODE(SUBSTRING(src.Txt, n.Pos, 1)) NOT IN (9, 10, 13)
                           THEN N''
                           ELSE SUBSTRING(src.Txt, n.Pos, 1)
                       END
                FROM (
                    SELECT TOP (LEN(CONVERT(NVARCHAR(MAX), LEFT(statement.StatementText, @MaxSqlTextChars)) + N'.') - 1)
                        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS Pos
                    FROM sys.all_columns a1
                    CROSS JOIN sys.all_columns a2
                ) n
                CROSS APPLY (SELECT LEFT(statement.StatementText, @MaxSqlTextChars) AS Txt) src
                FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)') AS NVARCHAR(MAX))
        )
    END,
    SqlTextOriginalChars = sqlLength.OriginalChars,
    SqlTextTruncated = CASE
        WHEN sqlLength.OriginalChars IS NULL THEN NULL
        WHEN sqlLength.OriginalChars > @MaxSqlTextChars THEN 1
        ELSE 0
    END,
    SqlTextEncrypted = txt.encrypted,
    IsMonitorBatch = CASE
        WHEN txt.text IS NULL THEN NULL
        WHEN LEFT(txt.text, 23) = N'-- SQL_MONITOR_DEPTH_V1' THEN 1
        ELSE 0
    END
FROM #CAStats captured
OUTER APPLY sys.dm_exec_sql_text(captured.SqlHandle) txt
OUTER APPLY (
    SELECT CASE
        WHEN txt.text IS NOT NULL
         AND captured.StatementStartOffset >= 0
         AND captured.StatementStartOffset <= DATALENGTH(txt.text)
         AND (captured.StatementEndOffset = -1 OR captured.StatementEndOffset >= captured.StatementStartOffset)
        THEN SUBSTRING(
            txt.text,
            captured.StatementStartOffset / 2 + 1,
            (CASE
                WHEN captured.StatementEndOffset = -1 OR captured.StatementEndOffset > DATALENGTH(txt.text)
                THEN DATALENGTH(txt.text)
                ELSE captured.StatementEndOffset
             END - captured.StatementStartOffset) / 2 + 1
        )
    END AS StatementText
) statement
OUTER APPLY (
    SELECT CASE
        WHEN statement.StatementText IS NULL THEN NULL
        ELSE LEN(CONVERT(NVARCHAR(MAX), statement.StatementText) + N'.') - 1
    END AS OriginalChars
) sqlLength;





(
    SELECT @SqlStyle AS [@style],
           CASE
               WHEN @IncludeSqlText = 0 THEN N'Texto SQL deshabilitado.'
               WHEN SqlTextEncrypted = 1 THEN N'Texto cifrado: no disponible.'
               ELSE COALESCE(
                   NULLIF(
                       (
                           SELECT CAST((
                               SELECT CASE
                                          WHEN UNICODE(SUBSTRING(src.Txt, n.Pos, 1)) < 32
                                               AND UNICODE(SUBSTRING(src.Txt, n.Pos, 1)) NOT IN (9, 10, 13)
                                          THEN N''
                                          ELSE SUBSTRING(src.Txt, n.Pos, 1)
                                      END
                               FROM (
                                   SELECT TOP (LEN(CONVERT(NVARCHAR(MAX), LEFT(SqlText, @MaxHtmlSqlChars)) + N'.') - 1)
                                       ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS Pos
                                   FROM sys.all_columns a1
                                   CROSS JOIN sys.all_columns a2
                               ) n
                               CROSS APPLY (SELECT LEFT(SqlText, @MaxHtmlSqlChars) AS Txt) src
                               FOR XML PATH(''), TYPE
                           ).value('.', 'NVARCHAR(MAX)') AS NVARCHAR(MAX))
                       ),
                       N''
                   ),
                   N'Texto no disponible; el plan pudo salir de cache. Consulte cobertura.'
               )
           END AS [text()]
    FOR XML PATH('pre'), TYPE
)
