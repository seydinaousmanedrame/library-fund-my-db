-- Скрипт 3. Представления для отчетов о движении фонда и книгообеспеченности
USE library_fund;

-- Часть 1 книги суммарного учета: поступления
CREATE OR REPLACE VIEW v_ksu_receipts AS
SELECT r.ksu_number, r.receipt_date, s.name AS supplier,
       r.source_doc_type, r.source_doc_no, r.source_doc_date,
       COUNT(c.copy_id) AS copies, COALESCE(SUM(c.price), 0) AS total_cost
FROM receipt r
LEFT JOIN supplier s ON s.supplier_id = r.supplier_id
LEFT JOIN copy c ON c.receipt_id = r.receipt_id
GROUP BY r.receipt_id;

-- Часть 2 книги суммарного учета: выбытие по утвержденным актам
CREATE OR REPLACE VIEW v_ksu_writeoffs AS
SELECT a.act_number, a.act_date,
       COUNT(c.copy_id) AS copies, COALESCE(SUM(c.price), 0) AS total_cost
FROM writeoff_act a
JOIN copy c ON c.writeoff_act_id = a.act_id
WHERE a.status = 'approved'
GROUP BY a.act_id;

-- Часть 3 книги суммарного учета: итоги движения фонда по годам
CREATE OR REPLACE VIEW v_fund_movement AS
WITH years AS (
  SELECT DISTINCT YEAR(receipt_date) AS y FROM receipt
  UNION
  SELECT DISTINCT YEAR(act_date) FROM writeoff_act WHERE status = 'approved'
),
inflow AS (
  SELECT YEAR(r.receipt_date) AS y, COUNT(*) AS n
  FROM copy c JOIN receipt r ON r.receipt_id = c.receipt_id
  GROUP BY YEAR(r.receipt_date)
),
outflow AS (
  SELECT YEAR(a.act_date) AS y, COUNT(*) AS n
  FROM copy c JOIN writeoff_act a ON a.act_id = c.writeoff_act_id
  WHERE a.status = 'approved'
  GROUP BY YEAR(a.act_date)
)
SELECT yr.y AS year,
       COALESCE((SELECT SUM(n) FROM inflow  WHERE inflow.y  < yr.y), 0)
     - COALESCE((SELECT SUM(n) FROM outflow WHERE outflow.y < yr.y), 0) AS at_start,
       COALESCE((SELECT n FROM inflow  WHERE inflow.y  = yr.y), 0) AS received,
       COALESCE((SELECT n FROM outflow WHERE outflow.y = yr.y), 0) AS withdrawn,
       COALESCE((SELECT SUM(n) FROM inflow  WHERE inflow.y  <= yr.y), 0)
     - COALESCE((SELECT SUM(n) FROM outflow WHERE outflow.y <= yr.y), 0) AS at_end
FROM years yr;

-- Книгообеспеченность: K = число экземпляров в фонде / число обучающихся
CREATE OR REPLACE VIEW v_book_provision AS
SELECT o.academic_year, d.department_id, d.discipline_id, d.name AS discipline,
       p.code AS program_code, b.book_id, b.title, bd.kind,
       o.student_count,
       COALESCE(cnt.copies, 0) AS copies,
       ROUND(COALESCE(cnt.copies, 0) / o.student_count, 2) AS k,
       COALESCE(cnt.copies, 0) / o.student_count < 0.25 AS below_norm
FROM discipline_offering o
JOIN discipline d       ON d.discipline_id = o.discipline_id
JOIN program p          ON p.program_id = o.program_id
JOIN book_discipline bd ON bd.discipline_id = o.discipline_id
JOIN book b             ON b.book_id = bd.book_id
LEFT JOIN (
  SELECT book_id, COUNT(*) AS copies
  FROM copy
  WHERE status <> 'written_off'
  GROUP BY book_id
) cnt ON cnt.book_id = bd.book_id
WHERE bd.kind = 'main';

-- Должники (без контактных данных читателей)
CREATE OR REPLACE VIEW v_overdue AS
SELECT l.loan_id, l.reader_id, c.registration_no, b.title, l.due_date
FROM loan l
JOIN copy c ON c.copy_id = l.copy_id
JOIN book b ON b.book_id = c.book_id
WHERE l.return_date IS NULL AND l.due_date < CURRENT_DATE;
