-- Скрипт 4. Роли и права доступа на уровне СУБД
-- Сервер приложений подключается к базе под учетной записью, соответствующей роли пользователя.
USE library_fund;

DROP ROLE IF EXISTS r_admin, r_acquisitions, r_librarian, r_department, r_reader;
CREATE ROLE r_admin, r_acquisitions, r_librarian, r_department, r_reader;

-- Администратор: учетные записи и справочники, журнал только для чтения
GRANT SELECT, INSERT, UPDATE ON library_fund.app_user   TO r_admin;
GRANT SELECT, INSERT, UPDATE ON library_fund.department TO r_admin;
GRANT SELECT, INSERT, UPDATE ON library_fund.program    TO r_admin;
GRANT SELECT ON library_fund.audit_log TO r_admin;

-- Комплектатор: заявки, заказы, поступления, отчеты о движении фонда
GRANT SELECT, UPDATE ON library_fund.acquisition_request TO r_acquisitions;
GRANT SELECT, INSERT, UPDATE ON library_fund.purchase_order TO r_acquisitions;
GRANT SELECT, INSERT, UPDATE ON library_fund.order_item     TO r_acquisitions;
GRANT SELECT, INSERT, UPDATE ON library_fund.supplier       TO r_acquisitions;
GRANT SELECT, INSERT ON library_fund.receipt TO r_acquisitions;
GRANT SELECT, INSERT ON library_fund.book    TO r_acquisitions;
GRANT SELECT ON library_fund.v_ksu_receipts   TO r_acquisitions;
GRANT SELECT ON library_fund.v_ksu_writeoffs  TO r_acquisitions;
GRANT SELECT ON library_fund.v_fund_movement  TO r_acquisitions;
GRANT SELECT ON library_fund.v_book_provision TO r_acquisitions;

-- Библиотекарь: экземпляры, выдача, списание (изменения только через процедуры)
GRANT SELECT ON library_fund.copy   TO r_librarian;
GRANT SELECT ON library_fund.book   TO r_librarian;
GRANT SELECT, INSERT ON library_fund.reader TO r_librarian;
GRANT SELECT, INSERT ON library_fund.loan   TO r_librarian;
GRANT SELECT, INSERT ON library_fund.writeoff_act  TO r_librarian;
GRANT SELECT, INSERT ON library_fund.writeoff_item TO r_librarian;
GRANT SELECT ON library_fund.v_overdue TO r_librarian;
GRANT EXECUTE ON PROCEDURE library_fund.add_copies  TO r_librarian;
GRANT EXECUTE ON PROCEDURE library_fund.return_copy TO r_librarian;

-- Утверждение акта выполняет председатель комиссии (роль администратора)
GRANT EXECUTE ON PROCEDURE library_fund.approve_writeoff TO r_admin;

-- Представитель кафедры: заявки и книгообеспеченность, без персональных данных
GRANT SELECT, INSERT ON library_fund.acquisition_request TO r_department;
GRANT SELECT, INSERT, DELETE ON library_fund.book_discipline TO r_department;
GRANT SELECT ON library_fund.discipline TO r_department;
GRANT SELECT ON library_fund.v_book_provision TO r_department;

-- Читатель: каталог и собственные выдачи через процедуру
GRANT SELECT ON library_fund.book        TO r_reader;
GRANT SELECT ON library_fund.author      TO r_reader;
GRANT SELECT ON library_fund.book_author TO r_reader;
GRANT EXECUTE ON PROCEDURE library_fund.my_loans TO r_reader;

-- Учетные записи сервера приложений (пароли тестовые, только для локального стенда)
DROP USER IF EXISTS 'app_admin'@'localhost', 'app_acq'@'localhost', 'app_lib'@'localhost',
                    'app_dep'@'localhost', 'app_reader'@'localhost';
CREATE USER 'app_admin'@'localhost'  IDENTIFIED BY 'test_admin'  DEFAULT ROLE r_admin;
CREATE USER 'app_acq'@'localhost'    IDENTIFIED BY 'test_acq'    DEFAULT ROLE r_acquisitions;
CREATE USER 'app_lib'@'localhost'    IDENTIFIED BY 'test_lib'    DEFAULT ROLE r_librarian;
CREATE USER 'app_dep'@'localhost'    IDENTIFIED BY 'test_dep'    DEFAULT ROLE r_department;
CREATE USER 'app_reader'@'localhost' IDENTIFIED BY 'test_reader' DEFAULT ROLE r_reader;
GRANT r_admin        TO 'app_admin'@'localhost';
GRANT r_acquisitions TO 'app_acq'@'localhost';
GRANT r_librarian    TO 'app_lib'@'localhost';
GRANT r_department   TO 'app_dep'@'localhost';
GRANT r_reader       TO 'app_reader'@'localhost';
