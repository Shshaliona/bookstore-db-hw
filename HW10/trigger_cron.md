# HW10. Триггеры и кроны

База данных BookStore, PostgreSQL.

## 1. Триггеры

### 1.1. NEW — удаление лишних пробелов из названия книги

```sql
CREATE OR REPLACE FUNCTION hw10_trim_book_title()
RETURNS TRIGGER AS $$
BEGIN
    NEW.title := btrim(NEW.title);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER hw10_new_title
BEFORE UPDATE OF title ON books
FOR EACH ROW
EXECUTE FUNCTION hw10_trim_book_title();
```

Проверка:

```sql
BEGIN;

UPDATE books
SET title = '  ' || title || '  '
WHERE id = 1
RETURNING id, title, length(title) AS title_length;
```

![Результат NEW](img/1.png)

```sql
ROLLBACK;
```

### 1.2. OLD — сохранение предыдущей цены книги

```sql
CREATE TABLE IF NOT EXISTS hw10_price_history (
    id BIGSERIAL PRIMARY KEY,
    book_id INT NOT NULL,
    old_price NUMERIC(10, 2),
    new_price NUMERIC(10, 2),
    changed_at TIMESTAMPTZ DEFAULT now()
);

CREATE OR REPLACE FUNCTION hw10_log_book_price()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO hw10_price_history (book_id, old_price, new_price)
    VALUES (OLD.id, OLD.price, NEW.price);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER hw10_old_price
AFTER UPDATE OF price ON books
FOR EACH ROW
WHEN (OLD.price IS DISTINCT FROM NEW.price)
EXECUTE FUNCTION hw10_log_book_price();
```

Проверка:

```sql
BEGIN;

UPDATE books SET price = price + 100 WHERE id = 1;

SELECT book_id, old_price, new_price, changed_at
FROM hw10_price_history
WHERE book_id = 1
ORDER BY id DESC
LIMIT 1;
```

![История изменения цены](img/2.png)

```sql
ROLLBACK;
```

### 1.3. BEFORE — проверка количества книг на складе

```sql
CREATE OR REPLACE FUNCTION hw10_check_stock()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.stock_quantity < 0 THEN
        RAISE EXCEPTION 'Количество книг не может быть отрицательным';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER hw10_before_stock
BEFORE UPDATE OF stock_quantity ON books
FOR EACH ROW
EXECUTE FUNCTION hw10_check_stock();
```

Проверка (выполнить отдельно от ROLLBACK):

```sql
BEGIN;
UPDATE books SET stock_quantity = -1 WHERE id = 2;
```

![Проверка BEFORE](img/3.png)

```sql
ROLLBACK;
```

### 1.4. AFTER — уведомление об изменении позиции заказа

```sql
CREATE OR REPLACE FUNCTION hw10_notify_order_item()
RETURNS TRIGGER AS $$
BEGIN
    RAISE NOTICE 'Заказ %, книга %: количество изменено с % на %',
        NEW.order_id, NEW.book_id, OLD.quantity, NEW.quantity;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER hw10_after_order_item
AFTER UPDATE OF quantity ON order_items
FOR EACH ROW
WHEN (OLD.quantity IS DISTINCT FROM NEW.quantity)
EXECUTE FUNCTION hw10_notify_order_item();
```

Проверка:

```sql
BEGIN;

UPDATE order_items
SET quantity = quantity + 1
WHERE order_id = 1 AND book_id = 1;
```

![Проверка AFTER](img/4.png)

```sql
ROLLBACK;
```

### 1.5. ROW LEVEL — уведомление для каждой изменённой книги

```sql
CREATE OR REPLACE FUNCTION hw10_log_stock_row()
RETURNS TRIGGER AS $$
BEGIN
    RAISE NOTICE 'Книга %, остаток: % -> %',
        NEW.id, OLD.stock_quantity, NEW.stock_quantity;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER hw10_row_stock
AFTER UPDATE OF stock_quantity ON books
FOR EACH ROW
EXECUTE FUNCTION hw10_log_stock_row();
```

Проверка:

```sql
BEGIN;

UPDATE books
SET stock_quantity = stock_quantity + 1
WHERE id IN (1, 2, 3);
```

![Проверка ROW LEVEL](img/5.png)

```sql
ROLLBACK;
```

### 1.6. STATEMENT LEVEL — уведомление об обновлении остатков

```sql
CREATE OR REPLACE FUNCTION hw10_log_stock_statement()
RETURNS TRIGGER AS $$
BEGIN
    RAISE NOTICE 'Операция % над таблицей % завершена', TG_OP, TG_TABLE_NAME;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER hw10_statement_stock
AFTER UPDATE OF stock_quantity ON books
FOR EACH STATEMENT
EXECUTE FUNCTION hw10_log_stock_statement();
```

Проверка:

```sql
BEGIN;

UPDATE books
SET stock_quantity = stock_quantity + 1
WHERE id IN (1, 2, 3);
```

![Проверка STATEMENT LEVEL](img/6.png)

```sql
ROLLBACK;
```

## 2. Список триггеров

```sql
SELECT c.relname AS table_name,
       t.tgname AS trigger_name,
       pg_get_triggerdef(t.oid) AS trigger_definition
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND NOT t.tgisinternal
  AND t.tgname LIKE 'hw10_%'
ORDER BY t.tgname;
```

![Список триггеров](img/7.png)

## 3. Кроны

Для запуска задач требуется `pg_cron`. Установите совместимое расширение на сервер, добавьте `pg_cron` в `shared_preload_libraries`, задайте `cron.database_name = 'bookstore-db'` и перезапустите PostgreSQL. Затем выполните в `bookstore-db`:

```sql
CREATE EXTENSION IF NOT EXISTS pg_cron;
```

Все команды создания cron-задач выполняются с включённым Auto-commit, вне тестовых транзакций.

### 3.1. Обновление общего количества книг на складе

```sql
CREATE TABLE IF NOT EXISTS hw10_store_stats (
    metric TEXT PRIMARY KEY,
    value NUMERIC NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);
```

```sql
SELECT cron.schedule(
    'hw10_stock_stats',
    '* * * * *',
    $$
    INSERT INTO public.hw10_store_stats (metric, value, updated_at)
    SELECT 'stock_total', COALESCE(SUM(stock_quantity), 0), now()
    FROM public.books
    ON CONFLICT (metric) DO UPDATE
    SET value = EXCLUDED.value, updated_at = EXCLUDED.updated_at;
    $$
);
```

![Создание задачи обновления остатков](img/8.png)

### 3.2. Обновление общей суммы заказов

```sql
SELECT cron.schedule(
    'hw10_order_stats',
    '* * * * *',
    $$
    INSERT INTO public.hw10_store_stats (metric, value, updated_at)
    SELECT 'orders_total', COALESCE(SUM(total_amount), 0), now()
    FROM public.orders
    ON CONFLICT (metric) DO UPDATE
    SET value = EXCLUDED.value, updated_at = EXCLUDED.updated_at;
    $$
);
```

![Создание задачи обновления суммы заказов](img/9.png)

### 3.3. Очистка старых записей истории цен

```sql
SELECT cron.schedule(
    'hw10_price_history_cleanup',
    '*/2 * * * *',
    $$
    DELETE FROM public.hw10_price_history
    WHERE changed_at < now() - INTERVAL '30 days';
    $$
);
```

![Создание задачи очистки истории](img/10.png)

### 3.4. Просмотр списка кронов

```sql
SELECT jobid, jobname, schedule, database, active
FROM cron.job
WHERE jobname IN (
    'hw10_stock_stats',
    'hw10_order_stats',
    'hw10_price_history_cleanup'
)
ORDER BY jobid;
```

![Список кронов](img/11.png)

### 3.5. Просмотр истории выполнения кронов

После наступления времени запуска всех трёх задач выполнить запрос:

```sql
SELECT j.jobname, r.status, r.return_message,
       r.start_time, r.end_time
FROM cron.job_run_details r
JOIN cron.job j ON j.jobid = r.jobid
WHERE j.jobname IN (
    'hw10_stock_stats',
    'hw10_order_stats',
    'hw10_price_history_cleanup'
)
ORDER BY r.start_time DESC
LIMIT 20;
```

![История выполнения кронов](img/12.png)
