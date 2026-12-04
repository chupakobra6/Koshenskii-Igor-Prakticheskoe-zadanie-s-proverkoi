-- 1. Доски с наибольшим числом изменений и число их активных редакторов.
WITH board_activity AS (
    SELECT b.board_id, b.title,
           count(e.event_id) AS edits,
           count(DISTINCT e.actor_id) AS editors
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
FROM board_activity
ORDER BY edits DESC, board_id
LIMIT 5;

-- 2. Журнал досок за период; у доски без событий остаётся строка.
SELECT b.board_id, b.title AS board_title, e.event_id, e.occurred_at,
       u.display_name AS actor, et.label AS action, ot.label AS object_type
FROM oltp.workspace AS w
INNER JOIN oltp.board AS b ON b.workspace_id = w.workspace_id
LEFT JOIN oltp.board_event AS e
       ON e.board_id = b.board_id
      AND e.occurred_at >= TIMESTAMPTZ '2026-11-24 00:00+00'
      AND e.occurred_at <  TIMESTAMPTZ '2026-12-01 00:00+00'
LEFT JOIN oltp.app_user AS u ON u.user_id = e.actor_id
LEFT JOIN oltp.event_type AS et ON et.event_code = e.event_code
LEFT JOIN oltp.board_object AS o
       ON o.board_id = e.board_id AND o.object_no = e.object_no
LEFT JOIN oltp.object_type AS ot ON ot.object_kind = o.object_kind
WHERE w.slug = 'school'
ORDER BY b.board_id, e.occurred_at, e.event_id;

-- 3. Сравнение дня с предыдущим календарным днём, включая дни без правок.
WITH days AS (
    SELECT DATE '2026-11-24' + d AS utc_day
    FROM generate_series(0, 6) AS offsets(d)
),
daily AS (
    SELECT b.board_id, b.title, d.utc_day, count(e.event_id) AS edits
    FROM oltp.workspace AS w
    JOIN oltp.board AS b ON b.workspace_id = w.workspace_id
    CROSS JOIN days AS d
    LEFT JOIN oltp.board_event AS e
           ON e.board_id = b.board_id
          AND e.event_code IN ('object_edit', 'object_move')
          AND e.occurred_at >= (d.utc_day::timestamp AT TIME ZONE 'UTC')
          AND e.occurred_at <  ((d.utc_day + 1)::timestamp AT TIME ZONE 'UTC')
    WHERE w.slug = 'school'
    GROUP BY b.board_id, b.title, d.utc_day
)
SELECT board_id, title, utc_day, edits,
       lag(edits) OVER timeline AS previous_day_edits,
       sum(edits) OVER (
           timeline ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS cumulative_edits
FROM daily
WINDOW timeline AS (PARTITION BY board_id ORDER BY utc_day)
ORDER BY board_id, utc_day;
