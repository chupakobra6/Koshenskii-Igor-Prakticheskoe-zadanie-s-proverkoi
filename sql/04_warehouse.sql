BEGIN ISOLATION LEVEL REPEATABLE READ;

CREATE SCHEMA dm;

CREATE TABLE dm.dim_day (
    day_key date PRIMARY KEY
);

CREATE TABLE dm.dim_board (
    board_id integer PRIMARY KEY,
    board_title text NOT NULL,
    workspace_slug text NOT NULL,
    workspace_title text NOT NULL
);

CREATE TABLE dm.dim_actor (
    actor_id integer PRIMARY KEY,
    display_name text NOT NULL
);

CREATE TABLE dm.dim_event_type (
    event_code text PRIMARY KEY,
    event_label text NOT NULL
);

CREATE TABLE dm.dim_object_type (
    object_kind text PRIMARY KEY,
    object_label text NOT NULL
);

CREATE TABLE dm.fact_event (
    event_id bigint PRIMARY KEY,
    day_key date NOT NULL REFERENCES dm.dim_day,
    board_id integer NOT NULL REFERENCES dm.dim_board,
    actor_id integer NOT NULL REFERENCES dm.dim_actor,
    event_code text NOT NULL REFERENCES dm.dim_event_type,
    object_kind text NOT NULL REFERENCES dm.dim_object_type,
    event_count smallint NOT NULL DEFAULT 1 CHECK (event_count = 1)
);

-- Один CALL обновляет всю звезду. Ошибка откатывает пересборку.
CREATE PROCEDURE dm.refresh_star()
LANGUAGE SQL
AS $$
    TRUNCATE dm.fact_event, dm.dim_day, dm.dim_board, dm.dim_actor,
             dm.dim_event_type, dm.dim_object_type;

    INSERT INTO dm.dim_day(day_key)
    SELECT bounds.first_day + d
    FROM (
        SELECT (min(occurred_at) AT TIME ZONE 'UTC')::date AS first_day,
               (max(occurred_at) AT TIME ZONE 'UTC')::date AS last_day
        FROM oltp.board_event
    ) AS bounds
    CROSS JOIN LATERAL generate_series(0, bounds.last_day - bounds.first_day) AS days(d);

    INSERT INTO dm.dim_board
    SELECT b.board_id, b.title, w.slug, w.title
    FROM oltp.board AS b JOIN oltp.workspace AS w USING (workspace_id);

    INSERT INTO dm.dim_actor
    SELECT user_id, display_name FROM oltp.app_user;

    INSERT INTO dm.dim_event_type
    SELECT event_code, label FROM oltp.event_type;

    INSERT INTO dm.dim_object_type
    SELECT object_kind, label FROM oltp.object_type
    UNION ALL SELECT 'no_object', 'Без объекта';

    INSERT INTO dm.fact_event (event_id, day_key, board_id, actor_id, event_code, object_kind)
    SELECT e.event_id, (e.occurred_at AT TIME ZONE 'UTC')::date, e.board_id,
           e.actor_id, e.event_code, coalesce(o.object_kind, 'no_object')
    FROM oltp.board_event AS e
    LEFT JOIN oltp.board_object AS o
           ON o.board_id = e.board_id AND o.object_no = e.object_no;
$$;

CALL dm.refresh_star();

COMMIT;

-- Сверка звезды с итогом первого операционного запроса.
SELECT b.board_id, b.board_title AS title, coalesce(sum(f.event_count), 0) AS edits
FROM dm.dim_board AS b
LEFT JOIN dm.fact_event AS f
       ON f.board_id = b.board_id
      AND f.event_code IN ('object_edit', 'object_move')
      AND f.day_key >= DATE '2026-11-24'
      AND f.day_key <  DATE '2026-12-01'
WHERE b.workspace_slug = 'school'
GROUP BY b.board_id, b.board_title
ORDER BY edits DESC, b.board_id;
