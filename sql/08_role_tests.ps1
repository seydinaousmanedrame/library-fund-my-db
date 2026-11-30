# Скрипт 8. Проверка разграничения доступа: каждая проверка выполняется
# от имени учетной записи сервера приложений с соответствующей ролью.
# Параметры: путь к клиенту mysql и порт локального стенда.
param(
    [string]$Mysql = "mysql",
    [int]$Port = 3307
)

$tests = @(
    @{ Id = "Р1"; User = "app_dep";    Pass = "test_dep";    Expect = "отказ";  Sql = "SELECT COUNT(*) FROM library_fund.reader;" },
    @{ Id = "Р2"; User = "app_dep";    Pass = "test_dep";    Expect = "успех";  Sql = "SELECT COUNT(*) FROM library_fund.v_book_provision WHERE academic_year = 2025;" },
    @{ Id = "Р3"; User = "app_dep";    Pass = "test_dep";    Expect = "отказ";  Sql = "SELECT COUNT(*) FROM library_fund.loan;" },
    @{ Id = "Р4"; User = "app_reader"; Pass = "test_reader"; Expect = "отказ";  Sql = "SELECT COUNT(*) FROM library_fund.loan;" },
    @{ Id = "Р5"; User = "app_reader"; Pass = "test_reader"; Expect = "успех";  Sql = "CALL library_fund.my_loans(1);" },
    @{ Id = "Р6"; User = "app_reader"; Pass = "test_reader"; Expect = "успех";  Sql = "SELECT COUNT(*) FROM library_fund.book;" },
    @{ Id = "Р7"; User = "app_lib";    Pass = "test_lib";    Expect = "отказ";  Sql = "UPDATE library_fund.copy SET status = 'available' WHERE copy_id = 10;" },
    @{ Id = "Р8"; User = "app_lib";    Pass = "test_lib";    Expect = "отказ";  Sql = "CALL library_fund.approve_writeoff(1);" },
    @{ Id = "Р9"; User = "app_acq";    Pass = "test_acq";    Expect = "отказ";  Sql = "SELECT COUNT(*) FROM library_fund.reader;" },
    @{ Id = "Р10"; User = "app_admin"; Pass = "test_admin";  Expect = "отказ";  Sql = "DELETE FROM library_fund.audit_log;" }
)

foreach ($t in $tests) {
    $out = & $Mysql --host=127.0.0.1 --port=$Port --user=$($t.User) --password=$($t.Pass) `
        --default-character-set=utf8mb4 --batch --skip-column-names -e $t.Sql 2>&1 |
        Where-Object { $_ -notmatch "Using a password" }
    $ok = ($LASTEXITCODE -eq 0)
    $fact = if ($ok) { "успех" } else { "отказ" }
    $mark = if ($fact -eq $t.Expect) { "OK" } else { "НЕСООТВЕТСТВИЕ" }
    $first = ($out | Select-Object -First 1)
    Write-Output ("{0}`t{1}`tожидается: {2}`tфакт: {3}`t{4}`t{5}" -f $t.Id, $t.User, $t.Expect, $fact, $mark, $first)
}
