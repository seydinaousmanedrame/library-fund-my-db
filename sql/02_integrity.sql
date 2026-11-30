-- Скрипт 2. Триггеры и хранимые процедуры, обеспечивающие целостность учета
USE library_fund;

DELIMITER $$

-- Срок возврата (из прототипа): 30 дней преподавателям, 14 дней остальным
CREATE TRIGGER trg_loan_before_insert
BEFORE INSERT ON loan
FOR EACH ROW
BEGIN
  DECLARE v_days INT;
  DECLARE v_status VARCHAR(20);

  SELECT status INTO v_status FROM copy WHERE copy_id = NEW.copy_id FOR UPDATE;
  IF v_status IS NULL OR v_status <> 'available' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Экземпляр недоступен для выдачи';
  END IF;

  SELECT CASE WHEN type = 'teacher' THEN 30 ELSE 14 END INTO v_days
  FROM reader WHERE reader_id = NEW.reader_id;
  SET NEW.due_date = DATE_ADD(NEW.loan_date, INTERVAL v_days DAY);
END$$

CREATE TRIGGER trg_loan_after_insert
AFTER INSERT ON loan
FOR EACH ROW
BEGIN
  UPDATE copy SET status = 'loaned' WHERE copy_id = NEW.copy_id;
END$$

-- Запись об экземпляре не удаляется: регистрационный номер не используется повторно
CREATE TRIGGER trg_copy_before_delete
BEFORE DELETE ON copy
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Удаление экземпляра запрещено, используйте списание';
END$$

-- Регистрационный номер нельзя изменить после присвоения
CREATE TRIGGER trg_copy_before_update
BEFORE UPDATE ON copy
FOR EACH ROW
BEGIN
  IF NEW.registration_no <> OLD.registration_no THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Регистрационный номер изменять нельзя';
  END IF;
  IF OLD.status = 'written_off' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Списанный экземпляр изменять нельзя';
  END IF;
END$$

-- Журнал изменений учетных регистров
CREATE TRIGGER trg_receipt_audit AFTER INSERT ON receipt FOR EACH ROW
  INSERT INTO audit_log (db_user, action, table_name, record_id)
  VALUES (USER(), 'insert', 'receipt', NEW.receipt_id)$$

CREATE TRIGGER trg_act_audit AFTER UPDATE ON writeoff_act FOR EACH ROW
  INSERT INTO audit_log (db_user, action, table_name, record_id)
  VALUES (USER(), CONCAT('status:', NEW.status), 'writeoff_act', NEW.act_id)$$

-- Добавление экземпляров в партию поступления с присвоением регистрационных номеров
CREATE PROCEDURE add_copies(IN p_receipt_id INT, IN p_book_id INT, IN p_qty INT, IN p_price DECIMAL(10,2))
SQL SECURITY DEFINER
BEGIN
  DECLARE v_last INT;
  DECLARE i INT DEFAULT 0;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  IF p_qty <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Количество должно быть положительным';
  END IF;

  START TRANSACTION;
  SELECT last_no INTO v_last FROM registration_counter WHERE id = 1 FOR UPDATE;
  WHILE i < p_qty DO
    SET i = i + 1;
    INSERT INTO copy (registration_no, barcode, book_id, receipt_id, price)
    VALUES (LPAD(v_last + i, 8, '0'), CONCAT('BC', LPAD(v_last + i, 10, '0')), p_book_id, p_receipt_id, p_price);
  END WHILE;
  UPDATE registration_counter SET last_no = v_last + p_qty WHERE id = 1;
  COMMIT;
END$$

-- Возврат экземпляра (развитие процедуры ReturnBook прототипа)
CREATE PROCEDURE return_copy(IN p_copy_id INT, IN p_return_date DATE, IN p_damaged BOOLEAN)
SQL SECURITY DEFINER
BEGIN
  DECLARE v_loan_id INT;
  DECLARE v_due DATE;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  SELECT loan_id, due_date INTO v_loan_id, v_due
  FROM loan WHERE copy_id = p_copy_id AND return_date IS NULL FOR UPDATE;
  IF v_loan_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Экземпляр не числится выданным';
  END IF;

  UPDATE loan SET return_date = p_return_date WHERE loan_id = v_loan_id;
  IF p_return_date > v_due THEN
    INSERT INTO fine (amount, loan_id) VALUES (DATEDIFF(p_return_date, v_due) * 10.00, v_loan_id);
  END IF;
  UPDATE copy SET status = IF(p_damaged, 'to_writeoff', 'available') WHERE copy_id = p_copy_id;
  COMMIT;
END$$

-- Утверждение акта о списании: все изменения выполняются одной транзакцией
CREATE PROCEDURE approve_writeoff(IN p_act_id INT)
SQL SECURITY DEFINER
BEGIN
  DECLARE v_status VARCHAR(10);
  DECLARE v_bad INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  SELECT status INTO v_status FROM writeoff_act WHERE act_id = p_act_id FOR UPDATE;
  IF v_status IS NULL OR v_status <> 'draft' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Акт не найден или уже рассмотрен';
  END IF;

  SELECT COUNT(*) INTO v_bad
  FROM writeoff_item wi JOIN copy c ON c.copy_id = wi.copy_id
  WHERE wi.act_id = p_act_id AND c.status IN ('loaned', 'written_off');
  IF v_bad > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'В акте есть выданные или уже списанные экземпляры';
  END IF;

  UPDATE copy c JOIN writeoff_item wi ON wi.copy_id = c.copy_id
  SET c.status = 'written_off', c.writeoff_act_id = p_act_id
  WHERE wi.act_id = p_act_id;

  UPDATE writeoff_act SET status = 'approved', approved_at = NOW() WHERE act_id = p_act_id;
  COMMIT;
END$$

-- Выдачи текущего читателя: читатель не имеет прямого доступа к таблице loan
CREATE PROCEDURE my_loans(IN p_reader_id INT)
SQL SECURITY DEFINER
BEGIN
  SELECT c.registration_no, b.title, l.loan_date, l.due_date, l.return_date
  FROM loan l
  JOIN copy c ON c.copy_id = l.copy_id
  JOIN book b ON b.book_id = c.book_id
  WHERE l.reader_id = p_reader_id
  ORDER BY l.loan_date DESC;
END$$

DELIMITER ;
