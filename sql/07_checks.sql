-- Проверки на демонстрационном наборе. Любая ошибка останавливает прогон.
BEGIN;

DO $$
BEGIN
    BEGIN
        INSERT INTO oltp.app_user (email, display_name)
        VALUES ('elena@example.invalid', 'Проверка');
        RAISE EXCEPTION 'UNIQUE разрешил повтор email';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO oltp.workspace (slug, title) VALUES ('bad-workspace', NULL);
        RAISE EXCEPTION 'NOT NULL разрешил пустое название';
    EXCEPTION WHEN not_null_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO oltp.board_event (board_id, actor_id, event_code, object_no, occurred_at)
        VALUES (2, 1, 'object_edit', 2, '2026-11-24 13:15+00');
        RAISE EXCEPTION 'FK разрешил объект с другой доски';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO oltp.board_event (board_id, actor_id, event_code, object_no, occurred_at)
        VALUES (1, 1, 'board_open', 1, '2026-11-24 13:15+00');
        RAISE EXCEPTION 'CHECK разрешил объект при открытии доски';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;

CALL dm.refresh_star();
CALL dm.refresh_star();

DO $$
BEGIN
    IF (SELECT count(*) FROM dm.fact_event) <> 11
       OR (SELECT count(*) FROM dm.fact_event WHERE object_kind = 'no_object') <> 2 THEN
        RAISE EXCEPTION 'Пересборка звезды исказила число событий';
    END IF;

    IF EXISTS (
        SELECT e.event_id, (e.occurred_at AT TIME ZONE 'UTC')::date, e.board_id,
               e.actor_id, e.event_code
        FROM oltp.board_event AS e
        EXCEPT
        SELECT event_id, day_key, board_id, actor_id, event_code
        FROM dm.fact_event
    ) THEN
        RAISE EXCEPTION 'Есть событие OLTP без соответствующего факта';
    END IF;
END $$;

SELECT 'OK: UNIQUE, NOT NULL, составной FK, CHECK и повторная пересборка звезды' AS result;
ROLLBACK;
