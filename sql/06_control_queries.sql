-- Скрипт 6. Контрольные запросы для проверки функциональных требований
-- Выполняется от имени администратора СУБД; ожидаемые ошибки помечены комментарием.
USE library_fund;

SELECT '--- Т1. Удаление экземпляра запрещено (ожидается ошибка)' AS test;
DELETE FROM copy WHERE copy_id = 1;

SELECT '--- Т2. Изменение регистрационного номера запрещено (ожидается ошибка)' AS test;
UPDATE copy SET registration_no = '99999999' WHERE copy_id = 2;

SELECT '--- Т3. Выдача списанного экземпляра запрещена (ожидается ошибка)' AS test;
INSERT INTO loan (loan_date, due_date, copy_id, reader_id) VALUES ('2026-11-20', '2026-11-20', 7, 1);

SELECT '--- Т4. Выдача уже выданного экземпляра запрещена (ожидается ошибка)' AS test;
INSERT INTO loan (loan_date, due_date, copy_id, reader_id) VALUES ('2026-11-20', '2026-11-20', 10, 1);

SELECT '--- Т5. Выдача доступного экземпляра преподавателю: срок 30 дней' AS test;
INSERT INTO loan (loan_date, due_date, copy_id, reader_id) VALUES ('2026-10-01', '2026-10-01', 2, 20);
SELECT l.loan_date, l.due_date, DATEDIFF(l.due_date, l.loan_date) AS days, c.status
FROM loan l JOIN copy c ON c.copy_id = l.copy_id
WHERE l.copy_id = 2 AND l.return_date IS NULL;

SELECT '--- Т6. Возврат с просрочкой 10 дней и повреждением: штраф и отбор к списанию' AS test;
CALL return_copy(2, '2026-11-10', TRUE);
SELECT f.amount, c.status
FROM loan l JOIN fine f ON f.loan_id = l.loan_id JOIN copy c ON c.copy_id = l.copy_id
WHERE l.copy_id = 2 AND l.return_date = '2026-11-10';

SELECT '--- Т7. Акт с выданным экземпляром не утверждается, изменения откатываются (ожидается ошибка)' AS test;
INSERT INTO writeoff_act (act_number, act_date) VALUES ('АС-ТЕСТ', '2026-11-20');
SET @act = LAST_INSERT_ID();
INSERT INTO writeoff_item (act_id, copy_id, reason) VALUES (@act, 2, 'wear'), (@act, 10, 'loss');
CALL approve_writeoff(@act);
SELECT a.status AS act_status, c.copy_id, c.status AS copy_status
FROM writeoff_act a JOIN writeoff_item wi ON wi.act_id = a.act_id JOIN copy c ON c.copy_id = wi.copy_id
WHERE a.act_id = @act;

SELECT '--- Т8. После исключения выданного экземпляра акт утверждается' AS test;
DELETE FROM writeoff_item WHERE act_id = @act AND copy_id = 10;
CALL approve_writeoff(@act);
SELECT a.status AS act_status, c.copy_id, c.status AS copy_status, c.writeoff_act_id
FROM writeoff_act a JOIN copy c ON c.writeoff_act_id = a.act_id WHERE a.act_id = @act;
SELECT * FROM v_ksu_writeoffs WHERE act_number = 'АС-ТЕСТ';
SELECT action, table_name, record_id FROM audit_log WHERE table_name = 'writeoff_act' AND record_id = @act;

SELECT '--- Т9. Регистрация поступления: новые номера продолжают последовательность' AS test;
INSERT INTO receipt (ksu_number, receipt_date, supplier_id, source_doc_type, source_doc_no, source_doc_date)
VALUES ('2026/ТЕСТ', '2026-11-20', 1, 'invoice', 'Н-ТЕСТ', '2026-11-19');
CALL add_copies(LAST_INSERT_ID(), 1, 3, 500.00);
SELECT registration_no, status FROM copy WHERE receipt_id = (SELECT receipt_id FROM receipt WHERE ksu_number = '2026/ТЕСТ');
SELECT last_no FROM registration_counter;

SELECT '--- Т10. Итоги движения фонда согласованы между годами и с фактическим наличием' AS test;
SELECT * FROM v_fund_movement ORDER BY year;
SELECT COUNT(*) AS rows_inconsistent
FROM v_fund_movement a JOIN v_fund_movement b ON b.year = a.year + 1
WHERE a.at_end <> b.at_start OR a.at_start + a.received - a.withdrawn <> a.at_end;
SELECT (SELECT at_end FROM v_fund_movement ORDER BY year DESC LIMIT 1) AS at_end_last_year,
       (SELECT COUNT(*) FROM copy WHERE status <> 'written_off') AS copies_in_fund;

SELECT '--- Т11. Книгообеспеченность: доля изданий ниже норматива 0,25 в 2025 году' AS test;
SELECT COUNT(*) AS positions, SUM(below_norm) AS below_norm,
       ROUND(AVG(k), 2) AS avg_k, MIN(k) AS min_k, MAX(k) AS max_k
FROM v_book_provision WHERE academic_year = 2025;
SELECT discipline, program_code, title, student_count, copies, k
FROM v_book_provision WHERE academic_year = 2025 AND discipline_id = 100;
