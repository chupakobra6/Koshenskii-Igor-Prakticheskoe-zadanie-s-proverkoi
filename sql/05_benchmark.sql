-- Запускать в учебной базе после run.psql. Все изменения откатываются.
-- section: setup
BEGIN;
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL jit = off;
SET LOCAL TIME ZONE 'UTC';
DROP INDEX IF EXISTS oltp.board_event_edits_board_time_idx;

INSERT INTO oltp.board_event (board_id, actor_id, event_code, object_no, occurred_at)
SELECT choice.board_id, (g % 5) + 1,
       CASE (g / 10) % 5
           WHEN 0 THEN 'board_open'
           WHEN 1 THEN 'object_move'
           ELSE 'object_edit'
       END,
       CASE WHEN (g / 10) % 5 = 0 THEN NULL ELSE 1 END,
       TIMESTAMPTZ '2026-06-02 00:00+00'
           + (g::bigint * 7919 % 262080) * INTERVAL '1 minute'
FROM generate_series(1, 300000) AS numbers(g)
CROSS JOIN LATERAL (
    SELECT CASE g % 10 WHEN 0 THEN 1 WHEN 1 THEN 2 ELSE 4 END AS board_id
) AS choice;

ANALYZE oltp.board_event;
ANALYZE oltp.board;
ANALYZE oltp.workspace;

-- section: baseline
-- Результат запроса 1, но время в предикате преобразуется в UTC-дату для каждой строки.
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY ON)
WITH board_activity AS (
    SELECT b.board_id, b.title,
           count(e.event_id) AS edits, count(DISTINCT e.actor_id) AS editors
    FROM oltp.workspace AS w
    JOIN oltp.board AS b ON b.workspace_id = w.workspace_id
    LEFT JOIN oltp.board_event AS e
           ON e.board_id = b.board_id
          AND e.event_code IN ('object_edit', 'object_move')
          AND (e.occurred_at AT TIME ZONE 'UTC')::date >= DATE '2026-11-24'
          AND (e.occurred_at AT TIME ZONE 'UTC')::date <  DATE '2026-12-01'
    WHERE w.slug = 'school'
    GROUP BY b.board_id, b.title
)
SELECT board_id, title, edits, editors
FROM board_activity ORDER BY edits DESC, board_id LIMIT 5;

-- section: range
-- Тот же запрос и набор строк, только фильтр без функции на столбце.
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY ON)
WITH board_activity AS (
    SELECT b.board_id, b.title,
           count(e.event_id) AS edits, count(DISTINCT e.actor_id) AS editors
    FROM oltp.workspace AS w
    JOIN oltp.board AS b ON b.workspace_id = w.workspace_id
    LEFT JOIN oltp.board_event AS e
           ON e.board_id = b.board_id
          AND e.event_code IN ('object_edit', 'object_move')
          AND e.occurred_at >= TIMESTAMPTZ '2026-11-24 00:00+00'
          AND e.occurred_at <  TIMESTAMPTZ '2026-12-01 00:00+00'
    WHERE w.slug = 'school'
    GROUP BY b.board_id, b.title
)
SELECT board_id, title, edits, editors
FROM board_activity ORDER BY edits DESC, board_id LIMIT 5;

-- section: index
CREATE INDEX board_event_edits_board_time_idx ON oltp.board_event (board_id, occurred_at)
WHERE event_code IN ('object_edit', 'object_move');

-- section: indexed
-- Запрос 1 после добавления индекса, без изменения SELECT или фильтров.
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY ON)
WITH board_activity AS (
    SELECT b.board_id, b.title,
           count(e.event_id) AS edits, count(DISTINCT e.actor_id) AS editors
    FROM oltp.workspace AS w
    JOIN oltp.board AS b ON b.workspace_id = w.workspace_id
    LEFT JOIN oltp.board_event AS e
           ON e.board_id = b.board_id
          AND e.event_code IN ('object_edit', 'object_move')
          AND e.occurred_at >= TIMESTAMPTZ '2026-11-24 00:00+00'
          AND e.occurred_at <  TIMESTAMPTZ '2026-12-01 00:00+00'
    WHERE w.slug = 'school'
    GROUP BY b.board_id, b.title
)
SELECT board_id, title, edits, editors
FROM board_activity ORDER BY edits DESC, board_id LIMIT 5;

-- section: finish
-- Убирает нагрузочные строки и тестовый индекс. Значения ID у последовательности
-- могут перескочить, как при любом ROLLBACK после получения identity.
ROLLBACK;
