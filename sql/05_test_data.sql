-- Скрипт 5. Генерация тестового набора данных
-- Выполняется после 01_schema.sql и до 02_integrity.sql, чтобы массовая загрузка
-- исторических выдач не проходила через триггеры оперативной работы.
-- Данные детерминированы: значения вычисляются по номеру строки.
USE library_fund;

-- Вспомогательная таблица чисел 1..1 000 000
CREATE TABLE seq (n INT PRIMARY KEY);
INSERT INTO seq (n)
SELECT a.d + 10*b.d + 100*c.d + 1000*d.d + 10000*e.d + 100000*f.d + 1
FROM (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) a,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) b,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) c,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) d,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) e,
     (SELECT 0 d UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
      UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) f;

-- Каталог
INSERT INTO publisher (name, address)
SELECT CONCAT('Издательство ', n), CONCAT('Город ', MOD(n, 40) + 1) FROM seq WHERE n <= 200;

INSERT INTO author (last_name, first_name)
SELECT CONCAT('Автор', n), CONCAT('Имя', MOD(n, 300)) FROM seq WHERE n <= 5000;

INSERT INTO book (title, isbn, publication_year, publisher_id)
SELECT CONCAT('Издание ', n), CONCAT('978-5-', LPAD(n, 8, '0')),
       1990 + MOD(n * 7, 36), MOD(n * 13, 200) + 1
FROM seq WHERE n <= 20000;

INSERT INTO book_author (book_id, author_id)
SELECT n, MOD(n * 31, 5000) + 1 FROM seq WHERE n <= 20000
UNION
SELECT n, MOD(n * 17, 5000) + 1 FROM seq WHERE n <= 20000 AND MOD(n, 2) = 0;

-- Учебный процесс
INSERT INTO department (name) SELECT CONCAT('Кафедра ', n) FROM seq WHERE n <= 30;

INSERT INTO program (code, name)
SELECT CONCAT('09.03.', LPAD(n, 2, '0')), CONCAT('Направление ', n) FROM seq WHERE n <= 40;

INSERT INTO discipline (name, department_id)
SELECT CONCAT('Дисциплина ', n), MOD(n, 30) + 1 FROM seq WHERE n <= 600;

-- Каждая дисциплина читается на двух направлениях в 2024 и 2025 учебных годах
INSERT INTO discipline_offering (discipline_id, program_id, academic_year, student_count)
SELECT d.n, MOD(d.n + k.k * 7, 40) + 1, y.y, 20 + MOD(d.n * 11 + k.k * 7 + y.y, 130)
FROM seq d
JOIN (SELECT 1 k UNION ALL SELECT 3) k
JOIN (SELECT 2024 y UNION ALL SELECT 2025) y
WHERE d.n <= 600;

-- По шесть основных и два дополнительных издания на дисциплину
INSERT INTO book_discipline (book_id, discipline_id, kind)
SELECT DISTINCT MOD(d.n * 97 + j.j * 2003, 20000) + 1, d.n, IF(j.j <= 6, 'main', 'additional')
FROM seq d
JOIN (SELECT n AS j FROM seq WHERE n <= 8) j
WHERE d.n <= 600;

-- Комплектование
INSERT INTO supplier (name, inn)
SELECT CONCAT('Поставщик ', n), LPAD(n * 1234567, 10, '0') FROM seq WHERE n <= 20;

INSERT INTO purchase_order (supplier_id, order_date, status)
SELECT MOD(n, 20) + 1, DATE_ADD('2016-01-10', INTERVAL n * 2 - 10 DAY), 'received'
FROM seq WHERE n <= 2000;

-- 2000 партий поступления с 2016 по 2026 год
INSERT INTO receipt (ksu_number, receipt_date, supplier_id, order_id, source_doc_type, source_doc_no, source_doc_date)
SELECT CONCAT(YEAR(DATE_ADD('2016-01-10', INTERVAL n * 2 DAY)), '/', n),
       DATE_ADD('2016-01-10', INTERVAL n * 2 DAY),
       MOD(n, 20) + 1, n,
       IF(MOD(n, 10) = 0, 'act', 'invoice'),
       CONCAT('Н-', n),
       DATE_ADD('2016-01-10', INTERVAL n * 2 - 1 DAY)
FROM seq WHERE n <= 2000;

-- 200 000 экземпляров: по 100 экземпляров в партии
INSERT INTO copy (registration_no, barcode, book_id, receipt_id, price, location, status)
SELECT LPAD(n, 8, '0'), CONCAT('BC', LPAD(n, 10, '0')),
       MOD(n * 7919, 20000) + 1,
       (n - 1) DIV 100 + 1,
       200 + MOD(n * 37, 1800),
       CONCAT('Зал ', MOD(n, 5) + 1),
       'available'
FROM seq WHERE n <= 200000;
UPDATE registration_counter SET last_no = 200000 WHERE id = 1;

-- Утвержденные акты о списании: 80 актов по 100 экземпляров (2019-2025)
INSERT INTO writeoff_act (act_number, act_date, status, approved_at)
SELECT CONCAT('АС-', n), DATE_ADD('2019-03-01', INTERVAL n * 30 DAY), 'approved',
       DATE_ADD('2019-03-01', INTERVAL n * 30 DAY)
FROM seq WHERE n <= 80;

INSERT INTO writeoff_item (act_id, copy_id, reason)
SELECT (n - 1) DIV 100 + 1, n * 7,
       ELT(MOD(n, 5) + 1, 'loss', 'wear', 'defect', 'obsolete', 'off_profile')
FROM seq WHERE n <= 8000;

UPDATE copy c JOIN writeoff_item wi ON wi.copy_id = c.copy_id
SET c.status = 'written_off', c.writeoff_act_id = wi.act_id;

-- Читатели
INSERT INTO reader (last_name, first_name, email, type, program_id, registration_date)
SELECT CONCAT('Читатель', n), CONCAT('Имя', MOD(n, 500)), CONCAT('reader', n, '@test.local'),
       IF(MOD(n, 20) = 0, 'teacher', IF(MOD(n, 50) = 1, 'staff', 'student')),
       MOD(n, 40) + 1, DATE_ADD('2016-09-01', INTERVAL MOD(n, 3000) DAY)
FROM seq WHERE n <= 10000;

-- 500 000 исторических выдач (возвращены), экземпляры не списаны
INSERT INTO loan (loan_date, due_date, return_date, copy_id, reader_id)
SELECT DATE_ADD('2019-09-01', INTERVAL MOD(n * 13, 2200) DAY),
       DATE_ADD('2019-09-01', INTERVAL MOD(n * 13, 2200) + 14 DAY),
       DATE_ADD('2019-09-01', INTERVAL MOD(n * 13, 2200) + MOD(n, 20) DAY),
       (MOD(n * 104729, 199999) + 1) DIV 7 * 7 + 1,
       MOD(n * 7, 10000) + 1
FROM seq WHERE n <= 500000;

-- 10 000 текущих выдач: номера экземпляров вида 7k+3 не пересекаются со списанными (7k)
INSERT INTO loan (loan_date, due_date, return_date, copy_id, reader_id)
SELECT DATE_ADD('2026-10-01', INTERVAL MOD(n, 50) DAY),
       DATE_ADD('2026-10-01', INTERVAL MOD(n, 50) + 14 DAY),
       NULL, n * 7 + 3, MOD(n * 3, 10000) + 1
FROM seq WHERE n <= 10000;
UPDATE copy c JOIN loan l ON l.copy_id = c.copy_id AND l.return_date IS NULL
SET c.status = 'loaned';

INSERT INTO fine (amount, loan_id)
SELECT DATEDIFF(return_date, due_date) * 10.00, loan_id
FROM loan WHERE return_date > due_date;

-- Учетные записи приложения (хеши условные)
INSERT INTO app_user (login, password_hash, role, reader_id, department_id)
VALUES ('admin', REPEAT('x', 60), 'admin', NULL, NULL),
       ('acq1',  REPEAT('x', 60), 'acquisitions', NULL, NULL),
       ('lib1',  REPEAT('x', 60), 'librarian', NULL, NULL),
       ('dep1',  REPEAT('x', 60), 'department', NULL, 1),
       ('reader1', REPEAT('x', 60), 'reader', 1, NULL);

DROP TABLE seq;
ANALYZE TABLE book, copy, loan, receipt, writeoff_act, writeoff_item, book_discipline, discipline_offering;
