-- Информационная система управления библиотечным фондом вуза
-- Скрипт 1. Структура базы данных (MySQL 8.4, InnoDB, utf8mb4)
-- Таблицы publisher, author, book, book_author, copy, reader, loan, fine
-- унаследованы от прототипа четвертого семестра и расширены.

DROP DATABASE IF EXISTS library_fund;
CREATE DATABASE library_fund CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE library_fund;

-- ---------------------------------------------------------------
-- Каталог (унаследовано от прототипа)
-- ---------------------------------------------------------------
CREATE TABLE publisher (
  publisher_id INT PRIMARY KEY AUTO_INCREMENT,
  name         VARCHAR(255) NOT NULL,
  address      VARCHAR(500)
);

CREATE TABLE author (
  author_id  INT PRIMARY KEY AUTO_INCREMENT,
  last_name  VARCHAR(100) NOT NULL,
  first_name VARCHAR(100) NOT NULL,
  birth_date DATE
);

-- Издание (в прототипе: Book)
CREATE TABLE book (
  book_id          INT PRIMARY KEY AUTO_INCREMENT,
  title            VARCHAR(255) NOT NULL,
  isbn             VARCHAR(20) UNIQUE,
  publication_year SMALLINT,
  summary          TEXT,
  publisher_id     INT,
  CONSTRAINT fk_book_publisher FOREIGN KEY (publisher_id) REFERENCES publisher(publisher_id),
  CONSTRAINT chk_book_year CHECK (publication_year IS NULL OR publication_year BETWEEN 1800 AND 2100)
);

CREATE TABLE book_author (
  book_id   INT NOT NULL,
  author_id INT NOT NULL,
  PRIMARY KEY (book_id, author_id),
  CONSTRAINT fk_ba_book   FOREIGN KEY (book_id)   REFERENCES book(book_id),
  CONSTRAINT fk_ba_author FOREIGN KEY (author_id) REFERENCES author(author_id)
);

-- ---------------------------------------------------------------
-- Учебный процесс (новое)
-- ---------------------------------------------------------------
CREATE TABLE department (
  department_id INT PRIMARY KEY AUTO_INCREMENT,
  name          VARCHAR(255) NOT NULL UNIQUE
);

CREATE TABLE program (
  program_id INT PRIMARY KEY AUTO_INCREMENT,
  code       VARCHAR(20)  NOT NULL,
  name       VARCHAR(255) NOT NULL,
  UNIQUE KEY uq_program_code (code)
);

CREATE TABLE discipline (
  discipline_id INT PRIMARY KEY AUTO_INCREMENT,
  name          VARCHAR(255) NOT NULL,
  department_id INT NOT NULL,
  CONSTRAINT fk_discipline_department FOREIGN KEY (department_id) REFERENCES department(department_id)
);

-- Дисциплина в учебном плане программы в конкретном учебном году
CREATE TABLE discipline_offering (
  offering_id   INT PRIMARY KEY AUTO_INCREMENT,
  discipline_id INT NOT NULL,
  program_id    INT NOT NULL,
  academic_year SMALLINT NOT NULL,
  student_count INT NOT NULL,
  UNIQUE KEY uq_offering (discipline_id, program_id, academic_year),
  CONSTRAINT fk_off_discipline FOREIGN KEY (discipline_id) REFERENCES discipline(discipline_id),
  CONSTRAINT fk_off_program    FOREIGN KEY (program_id)    REFERENCES program(program_id),
  CONSTRAINT chk_off_students  CHECK (student_count > 0)
);

-- Издание, рекомендованное рабочей программой дисциплины
CREATE TABLE book_discipline (
  book_id       INT NOT NULL,
  discipline_id INT NOT NULL,
  kind          ENUM('main','additional') NOT NULL DEFAULT 'main',
  PRIMARY KEY (book_id, discipline_id),
  KEY idx_bd_discipline (discipline_id),
  CONSTRAINT fk_bd_book       FOREIGN KEY (book_id)       REFERENCES book(book_id),
  CONSTRAINT fk_bd_discipline FOREIGN KEY (discipline_id) REFERENCES discipline(discipline_id)
);

-- ---------------------------------------------------------------
-- Комплектование (новое)
-- ---------------------------------------------------------------
CREATE TABLE supplier (
  supplier_id INT PRIMARY KEY AUTO_INCREMENT,
  name        VARCHAR(255) NOT NULL,
  inn         VARCHAR(12) UNIQUE
);

CREATE TABLE acquisition_request (
  request_id    INT PRIMARY KEY AUTO_INCREMENT,
  department_id INT NOT NULL,
  discipline_id INT NOT NULL,
  book_id       INT NOT NULL,
  quantity      INT NOT NULL,
  created_at    DATE NOT NULL,
  status        ENUM('new','ordered','done','rejected') NOT NULL DEFAULT 'new',
  CONSTRAINT fk_req_department FOREIGN KEY (department_id) REFERENCES department(department_id),
  CONSTRAINT fk_req_discipline FOREIGN KEY (discipline_id) REFERENCES discipline(discipline_id),
  CONSTRAINT fk_req_book       FOREIGN KEY (book_id)       REFERENCES book(book_id),
  CONSTRAINT chk_req_qty CHECK (quantity > 0)
);

CREATE TABLE purchase_order (
  order_id    INT PRIMARY KEY AUTO_INCREMENT,
  supplier_id INT NOT NULL,
  order_date  DATE NOT NULL,
  status      ENUM('open','received','cancelled') NOT NULL DEFAULT 'open',
  CONSTRAINT fk_order_supplier FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id)
);

CREATE TABLE order_item (
  order_id   INT NOT NULL,
  book_id    INT NOT NULL,
  request_id INT,
  quantity   INT NOT NULL,
  price      DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (order_id, book_id),
  CONSTRAINT fk_oi_order   FOREIGN KEY (order_id)   REFERENCES purchase_order(order_id),
  CONSTRAINT fk_oi_book    FOREIGN KEY (book_id)    REFERENCES book(book_id),
  CONSTRAINT fk_oi_request FOREIGN KEY (request_id) REFERENCES acquisition_request(request_id),
  CONSTRAINT chk_oi_qty   CHECK (quantity > 0),
  CONSTRAINT chk_oi_price CHECK (price >= 0)
);

-- ---------------------------------------------------------------
-- Учет фонда (новое): партия поступления = запись части 1 КСУ
-- ---------------------------------------------------------------
CREATE TABLE receipt (
  receipt_id      INT PRIMARY KEY AUTO_INCREMENT,
  ksu_number      VARCHAR(20) NOT NULL UNIQUE,
  receipt_date    DATE NOT NULL,
  supplier_id     INT,
  order_id        INT,
  source_doc_type ENUM('invoice','act') NOT NULL,
  source_doc_no   VARCHAR(50) NOT NULL,
  source_doc_date DATE NOT NULL,
  KEY idx_receipt_date (receipt_date),
  CONSTRAINT fk_receipt_supplier FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id),
  CONSTRAINT fk_receipt_order    FOREIGN KEY (order_id)    REFERENCES purchase_order(order_id)
);

-- Акт о списании = запись части 2 КСУ
CREATE TABLE writeoff_act (
  act_id      INT PRIMARY KEY AUTO_INCREMENT,
  act_number  VARCHAR(20) NOT NULL UNIQUE,
  act_date    DATE NOT NULL,
  status      ENUM('draft','approved','rejected') NOT NULL DEFAULT 'draft',
  approved_at DATETIME,
  KEY idx_act_status_date (status, act_date)
);

-- Экземпляр (в прототипе: Copy); registration_no не используется повторно
CREATE TABLE copy (
  copy_id         INT PRIMARY KEY AUTO_INCREMENT,
  registration_no VARCHAR(20) NOT NULL UNIQUE,
  barcode         VARCHAR(50) NOT NULL UNIQUE,
  book_id         INT NOT NULL,
  receipt_id      INT NOT NULL,
  price           DECIMAL(10,2) NOT NULL DEFAULT 0,
  location        VARCHAR(50),
  status          ENUM('available','loaned','to_writeoff','written_off') NOT NULL DEFAULT 'available',
  writeoff_act_id INT,
  KEY idx_copy_book_status (book_id, status),
  CONSTRAINT fk_copy_book    FOREIGN KEY (book_id)         REFERENCES book(book_id),
  CONSTRAINT fk_copy_receipt FOREIGN KEY (receipt_id)      REFERENCES receipt(receipt_id),
  CONSTRAINT fk_copy_act     FOREIGN KEY (writeoff_act_id) REFERENCES writeoff_act(act_id),
  CONSTRAINT chk_copy_price  CHECK (price >= 0),
  CONSTRAINT chk_copy_act    CHECK ((status = 'written_off') = (writeoff_act_id IS NOT NULL))
);

CREATE TABLE writeoff_item (
  act_id  INT NOT NULL,
  copy_id INT NOT NULL,
  reason  ENUM('loss','wear','defect','obsolete','off_profile') NOT NULL,
  PRIMARY KEY (act_id, copy_id),
  KEY idx_wi_copy (copy_id),
  CONSTRAINT fk_wi_act  FOREIGN KEY (act_id)  REFERENCES writeoff_act(act_id),
  CONSTRAINT fk_wi_copy FOREIGN KEY (copy_id) REFERENCES copy(copy_id)
);

-- Счетчик регистрационных номеров (выдает номера только по возрастанию)
CREATE TABLE registration_counter (
  id      TINYINT PRIMARY KEY,
  last_no INT NOT NULL
);
INSERT INTO registration_counter VALUES (1, 0);

-- ---------------------------------------------------------------
-- Обслуживание читателей (унаследовано и расширено)
-- ---------------------------------------------------------------
CREATE TABLE reader (
  reader_id         INT PRIMARY KEY AUTO_INCREMENT,
  last_name         VARCHAR(100) NOT NULL,
  first_name        VARCHAR(100) NOT NULL,
  email             VARCHAR(100) NOT NULL UNIQUE,
  phone             VARCHAR(20),
  type              ENUM('student','teacher','staff') NOT NULL,
  program_id        INT,
  registration_date DATE NOT NULL DEFAULT (CURRENT_DATE),
  CONSTRAINT fk_reader_program FOREIGN KEY (program_id) REFERENCES program(program_id)
);

CREATE TABLE loan (
  loan_id     INT PRIMARY KEY AUTO_INCREMENT,
  loan_date   DATE NOT NULL,
  due_date    DATE NOT NULL,
  return_date DATE,
  copy_id     INT NOT NULL,
  reader_id   INT NOT NULL,
  KEY idx_loan_reader (reader_id, return_date),
  KEY idx_loan_copy (copy_id, return_date),
  CONSTRAINT fk_loan_copy   FOREIGN KEY (copy_id)   REFERENCES copy(copy_id),
  CONSTRAINT fk_loan_reader FOREIGN KEY (reader_id) REFERENCES reader(reader_id),
  CONSTRAINT chk_loan_dates CHECK (due_date >= loan_date AND (return_date IS NULL OR return_date >= loan_date))
);

CREATE TABLE fine (
  fine_id INT PRIMARY KEY AUTO_INCREMENT,
  amount  DECIMAL(7,2) NOT NULL,
  paid    BOOLEAN NOT NULL DEFAULT FALSE,
  loan_id INT NOT NULL UNIQUE,
  CONSTRAINT fk_fine_loan FOREIGN KEY (loan_id) REFERENCES loan(loan_id),
  CONSTRAINT chk_fine_amount CHECK (amount > 0)
);

-- ---------------------------------------------------------------
-- Безопасность (новое)
-- ---------------------------------------------------------------
CREATE TABLE app_user (
  user_id       INT PRIMARY KEY AUTO_INCREMENT,
  login         VARCHAR(50) NOT NULL UNIQUE,
  password_hash CHAR(60) NOT NULL,             -- bcrypt, как в прототипе
  role          ENUM('admin','acquisitions','librarian','department','reader') NOT NULL,
  reader_id     INT UNIQUE,
  department_id INT,
  CONSTRAINT fk_user_reader     FOREIGN KEY (reader_id)     REFERENCES reader(reader_id),
  CONSTRAINT fk_user_department FOREIGN KEY (department_id) REFERENCES department(department_id)
);

CREATE TABLE audit_log (
  log_id     BIGINT PRIMARY KEY AUTO_INCREMENT,
  db_user    VARCHAR(100) NOT NULL,
  action     VARCHAR(50)  NOT NULL,
  table_name VARCHAR(50)  NOT NULL,
  record_id  INT,
  changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
