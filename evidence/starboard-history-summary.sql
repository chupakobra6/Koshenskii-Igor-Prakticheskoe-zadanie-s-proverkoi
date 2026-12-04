-- SQLite: агрегаты из локальной копии базы StarBoard.
-- Открывать базу с sqlite3 -readonly. Запрос не выводит ID и содержимое досок.
WITH saved_versions AS (
    SELECT count(h.version) AS version_count
    FROM boards AS b
    LEFT JOIN history AS h ON h.board = b.id
    GROUP BY b.id
)
SELECT version_count, count(*) AS board_count
FROM saved_versions
GROUP BY version_count
ORDER BY version_count;
