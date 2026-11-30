-- Скрипт 7. Оценка производительности типовых запросов (EXPLAIN ANALYZE)
USE library_fund;

-- З1. Поиск экземпляра по регистрационному номеру
EXPLAIN ANALYZE SELECT * FROM copy WHERE registration_no = '00123456';

-- З2. Выдачи одного читателя
EXPLAIN ANALYZE
SELECT c.registration_no, b.title, l.loan_date, l.due_date, l.return_date
FROM loan l JOIN copy c ON c.copy_id = l.copy_id JOIN book b ON b.book_id = c.book_id
WHERE l.reader_id = 4321;

-- З3. Книгообеспеченность одной дисциплины
EXPLAIN ANALYZE
SELECT * FROM v_book_provision WHERE academic_year = 2025 AND discipline_id = 100;

-- З4. Книгообеспеченность всех дисциплин учебного года
EXPLAIN ANALYZE
SELECT COUNT(*), SUM(below_norm) FROM v_book_provision WHERE academic_year = 2025;

-- З5. Итоги движения фонда по годам
EXPLAIN ANALYZE SELECT * FROM v_fund_movement;

-- З6. Список должников
EXPLAIN ANALYZE SELECT COUNT(*) FROM v_overdue;
