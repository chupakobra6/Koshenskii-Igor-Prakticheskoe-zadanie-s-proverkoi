BEGIN;

INSERT INTO oltp.app_user (user_id, email, display_name) VALUES
    (1, 'elena@example.invalid', 'Елена'),
    (2, 'kirill@example.invalid', 'Кирилл'),
    (3, 'maria@example.invalid', 'Мария'),
    (4, 'guest@example.invalid', 'Гость'),
    (5, 'anna@example.invalid', 'Анна');

INSERT INTO oltp.workspace (workspace_id, slug, title) VALUES
    (1, 'school', 'Учебная группа'),
    (2, 'lab', 'Проектная лаборатория');

INSERT INTO oltp.workspace_member (workspace_id, user_id, member_role, joined_at) VALUES
    (1, 1, 'owner',  '2026-09-01 09:00+00'),
    (1, 2, 'editor', '2026-09-01 09:15+00'),
    (1, 3, 'editor', '2026-09-01 09:20+00'),
    (2, 1, 'editor', '2026-09-01 09:00+00'),
    (2, 5, 'owner',  '2026-09-01 09:00+00');

INSERT INTO oltp.board (board_id, workspace_id, slug, title, created_at) VALUES
    (1, 1, 'algebra', 'Алгебра',   '2026-01-01 00:00+00'),
    (2, 1, 'physics', 'Физика',    '2026-01-01 00:00+00'),
    (3, 1, 'sandbox', 'Черновики', '2026-01-01 00:00+00'),
    (4, 2, 'review',  'Ревью',     '2026-01-01 00:00+00');

INSERT INTO oltp.object_type (object_kind, label) VALUES
    ('note', 'Заметка'), ('image', 'Изображение'), ('stroke', 'Штрих');

INSERT INTO oltp.board_object (board_id, object_no, object_kind, created_at) VALUES
    (1, 1, 'note',   '2026-01-01 01:00+00'),
    (1, 2, 'image',  '2026-01-01 01:00+00'),
    (2, 1, 'stroke', '2026-01-01 01:00+00'),
    (2, 3, 'note',   '2026-01-01 01:00+00'),
    (4, 1, 'note',   '2026-01-01 01:00+00');

INSERT INTO oltp.event_type (event_code, label) VALUES
    ('board_open',   'Открытие доски'),
    ('object_edit',  'Изменение объекта'),
    ('object_move',  'Перемещение объекта');

INSERT INTO oltp.board_event (board_id, actor_id, event_code, object_no, occurred_at) VALUES
    (1, 1, 'object_edit', 1,    '2026-11-23 23:59:59+00'), -- за левой границей
    (1, 1, 'object_edit', 1,    '2026-11-24 00:00:00+00'), -- левая граница
    (1, 1, 'object_move', 1,    '2026-11-24 10:00:00+00'),
    (1, 4, 'board_open',  NULL, '2026-11-24 11:00:00+00'),
    (1, 2, 'object_edit', 2,    '2026-11-26 13:15:00+00'),
    (1, 2, 'object_edit', 2,    '2026-11-29 12:00:00+00'),
    (2, 3, 'object_edit', 1,    '2026-11-24 13:00:00+00'),
    (2, 3, 'object_move', 3,    '2026-11-24 13:15:00+00'),
    (2, 4, 'board_open',  NULL, '2026-11-30 20:00:00+00'),
    (1, 1, 'object_edit', 1,    '2026-12-01 00:00:00+00'), -- правая граница
    (4, 5, 'object_edit', 1,    '2026-11-24 15:00:00+00'); -- другое пространство

ALTER TABLE oltp.app_user ALTER COLUMN user_id RESTART WITH 6;
ALTER TABLE oltp.workspace ALTER COLUMN workspace_id RESTART WITH 3;
ALTER TABLE oltp.board ALTER COLUMN board_id RESTART WITH 5;

COMMIT;
