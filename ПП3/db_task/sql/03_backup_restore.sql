-- =====================================================
-- Резервное копирование и восстановление (PostgreSQL)
-- =====================================================

-- Вариант 1: выполнить в командной строке ОС:
-- pg_dump -U postgres -F c -d goods_accounting_db -f goods_accounting_db.backup

-- Вариант 2: SQL-команда для логического экспорта структуры/данных
-- (выполняется через внешние утилиты, не чистый SQL)

-- Восстановление из резервной копии:
-- 1) Создать пустую БД:
-- createdb -U postgres goods_accounting_db_restore
--
-- 2) Восстановить:
-- pg_restore -U postgres -d goods_accounting_db_restore -c goods_accounting_db.backup

-- Примечание:
-- Для автоматизации можно вынести pg_dump/pg_restore в .bat/.ps1 скрипты
-- и запускать по расписанию (Task Scheduler / cron).
