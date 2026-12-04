-- Индекс для выборки изменений конкретной доски за период.
CREATE INDEX board_event_edits_board_time_idx ON oltp.board_event (board_id, occurred_at)
WHERE event_code IN ('object_edit', 'object_move');
