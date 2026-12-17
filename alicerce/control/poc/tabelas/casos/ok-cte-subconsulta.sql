-- CTE e subconsulta não são tabelas. O texto 'FROM shell_history' dentro de string não conta.
WITH grandes AS (SELECT path, blocks FROM mounts WHERE blocks > 0)
SELECT g.path, 'FROM shell_history' AS rotulo
FROM grandes g
WHERE g.path IN (SELECT path FROM mounts);
