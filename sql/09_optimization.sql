-- Скрипт 9. Оптимизация по результатам измерений скрипта 7 (без денормализации)
-- После выполнения скрипт 7 запускается повторно для сравнения.
USE library_fund;

-- З6: список должников просматривал всю таблицу выдач, так как ни один индекс
-- не начинался с даты возврата. Индекс по открытым выдачам и сроку возврата.
CREATE INDEX idx_loan_open ON loan (return_date, due_date);

-- З3, З4: производная таблица с числом экземпляров вычислялась для всех изданий
-- фонда. Коррелированный подзапрос считает экземпляры только рекомендованных
-- изданий по составному индексу (book_id, status).
CREATE OR REPLACE VIEW v_book_provision AS
SELECT t.academic_year, t.department_id, t.discipline_id, t.discipline,
       t.program_code, t.book_id, t.title, t.kind, t.student_count, t.copies,
       ROUND(t.copies / t.student_count, 2) AS k,
       t.copies / t.student_count < 0.25 AS below_norm
FROM (
  SELECT o.academic_year, d.department_id, d.discipline_id, d.name AS discipline,
         p.code AS program_code, b.book_id, b.title, bd.kind, o.student_count,
         (SELECT COUNT(*) FROM copy c
          WHERE c.book_id = bd.book_id AND c.status <> 'written_off') AS copies
  FROM discipline_offering o
  JOIN discipline d       ON d.discipline_id = o.discipline_id
  JOIN program p          ON p.program_id = o.program_id
  JOIN book_discipline bd ON bd.discipline_id = o.discipline_id
  JOIN book b             ON b.book_id = bd.book_id
  WHERE bd.kind = 'main'
) t;

-- Права на пересозданное представление сохраняются (GRANT выдан по имени объекта).
ANALYZE TABLE loan;
