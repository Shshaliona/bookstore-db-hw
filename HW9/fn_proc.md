# HW9. Хранимые процедуры и функции

## 1. Хранимые процедуры

### 1.1. Изменение цены книги

```sql
CREATE OR REPLACE PROCEDURE update_book_price(p_book_id INT, p_price NUMERIC)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE books
    SET price = p_price
    WHERE id = p_book_id;
END;
$$;
```

```sql
-- Меняем цену первой книги
BEGIN;
CALL update_book_price(1, 1800);
SELECT id, title, price FROM books WHERE id = 1;
```

Процедура принимает ID книги и новую цену. После вызова цена книги №1 составляет 1800.

![Изменение цены](img/1.png)

```sql
-- Возвращаем исходную цену
ROLLBACK;
```

### 1.2. Пополнение запасов книги

```sql
CREATE OR REPLACE PROCEDURE restock_book(p_book_id INT, p_quantity INT)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE books
    SET stock_quantity = stock_quantity + p_quantity
    WHERE id = p_book_id;
END;
$$;
```

```sql
-- Проверяем остаток до пополнения
SELECT id, title, stock_quantity FROM books WHERE id = 2;
```

![Исходный остаток](img/2_1.png)

```sql
BEGIN;
CALL restock_book(2, 5);
SELECT id, title, stock_quantity FROM books WHERE id = 2;
```

Количество экземпляров книги №2 увеличивается на 5.

![Остаток после пополнения](img/2_2.png)

```sql
ROLLBACK;
```

### 1.3. Добавление книги в заказ

```sql
CREATE OR REPLACE PROCEDURE add_book_to_order(
    p_order_id INT, p_book_id INT, p_quantity INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO order_items (order_id, book_id, quantity, price)
    SELECT p_order_id, id, p_quantity, price
    FROM books
    WHERE id = p_book_id;

    -- Пересчитываем стоимость заказа после добавления позиции
    UPDATE orders
    SET total_amount = total_amount + p_quantity * (
        SELECT price FROM books WHERE id = p_book_id
    )
    WHERE id = p_order_id;
END;
$$;
```

```sql
BEGIN;
CALL add_book_to_order(1, 3, 1);
SELECT * FROM order_items WHERE order_id = 1 AND book_id = 3;
```

![Новая позиция заказа](img/3_1.png)

```sql
SELECT id, total_amount FROM orders WHERE id = 1;
```

В заказ №1 добавляется один экземпляр книги №3. Стоимость заказа увеличивается на 1100 и при исходной сумме 2400 составляет 3500.

![Сумма заказа](img/3_2.png)

```sql
ROLLBACK;
```

### 1.4. Просмотр всех процедур

```sql
SELECT routine_name, routine_type
FROM information_schema.routines
WHERE routine_type = 'PROCEDURE' AND routine_schema = 'public'
ORDER BY routine_name;
```

![Список процедур](img/4.png)

## 2. Хранимые функции

### 2.1. Расчёт цены со скидкой

```sql
CREATE OR REPLACE FUNCTION price_with_discount(p_price NUMERIC, p_discount NUMERIC)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN ROUND(p_price * (1 - p_discount / 100), 2);
END;
$$;
```

```sql
SELECT title, price, price_with_discount(price, 10) AS discounted_price
FROM books
ORDER BY id;
```

Функция рассчитывает стоимость каждой книги со скидкой 10%. Цена в самой таблице не меняется.

![Цены со скидкой](img/5.png)

### 2.2. Стоимость позиции заказа

```sql
CREATE OR REPLACE FUNCTION item_cost(p_price NUMERIC, p_quantity INT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN p_price * p_quantity;
END;
$$;
```

```sql
SELECT order_id, book_id, quantity, price,
       item_cost(price, quantity) AS item_total
FROM order_items
ORDER BY order_id, book_id;
```

Функция умножает цену одного экземпляра на количество книг в позиции заказа.

![Стоимость позиций](img/6.png)

### 2.3. Проверка наличия книги

```sql
CREATE OR REPLACE FUNCTION has_enough_books(p_stock INT, p_quantity INT)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN p_stock >= p_quantity;
END;
$$;
```

```sql
SELECT title, stock_quantity,
       has_enough_books(stock_quantity, 5) AS available
FROM books
ORDER BY id;
```

Функция проверяет, есть ли в наличии хотя бы 5 экземпляров книги.

![Проверка наличия](img/7.png)

## 3. Функции с переменными

### 3.1. Количество заказов покупателя

```sql
CREATE OR REPLACE FUNCTION customer_order_count(p_customer_id INT)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    order_count INT;
BEGIN
    SELECT COUNT(*) INTO order_count
    FROM orders
    WHERE customer_id = p_customer_id;

    RETURN order_count;
END;
$$;
```

```sql
SELECT id, first_name, last_name,
       customer_order_count(id) AS order_count
FROM customers
ORDER BY id;
```

Количество заказов записывается в переменную `order_count`, после чего функция возвращает её значение.

![Количество заказов](img/8.png)

### 3.2. Расчёт общей стоимости заказа

```sql
CREATE OR REPLACE FUNCTION calculate_order_total(p_order_id INT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
    order_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(quantity * price), 0) INTO order_total
    FROM order_items
    WHERE order_id = p_order_id;

    RETURN order_total;
END;
$$;
```

```sql
SELECT id, total_amount, calculate_order_total(id) AS calculated_total
FROM orders
ORDER BY id;
```

Стоимость заказа рассчитывается по его позициям. Результат можно сравнить с суммой, записанной в таблице `orders`.

![Расчёт суммы заказа](img/9.png)

### 3.3. Средняя цена книг автора

```sql
CREATE OR REPLACE FUNCTION average_author_price(p_author_id INT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
    avg_price NUMERIC;
BEGIN
    SELECT ROUND(AVG(price), 2) INTO avg_price
    FROM books
    WHERE author_id = p_author_id;

    RETURN avg_price;
END;
$$;
```

```sql
SELECT id, first_name, last_name,
       average_author_price(id) AS average_price
FROM authors
ORDER BY id;
```

Средняя цена книг каждого автора сохраняется в переменную `avg_price`. Если у автора нет книг, функция возвращает NULL.

![Средняя цена книг](img/10.png)

### 3.4. Просмотр всех функций

```sql
SELECT routine_name, routine_type
FROM information_schema.routines
WHERE routine_type = 'FUNCTION' AND routine_schema = 'public'
ORDER BY routine_name;
```

![Список функций](img/11.png)

## 4. Блок DO

### Количество книг в магазине

```sql
DO $$
DECLARE
    book_count INT;
BEGIN
    SELECT COUNT(*) INTO book_count FROM books;
    RAISE NOTICE 'Количество наименований книг: %', book_count;
END;
$$ LANGUAGE plpgsql;
```

Блок выполняется один раз и выводит количество записей из таблицы `books`. Постоянная функция в базе не создаётся.

![Результат DO](img/12.png)

## 5. IF

### Определение ценовой категории книги

```sql
CREATE OR REPLACE FUNCTION book_price_category(p_price NUMERIC)
RETURNS VARCHAR
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_price < 1000 THEN
        RETURN 'Недорогая';
    ELSIF p_price <= 1200 THEN
        RETURN 'Средняя';
    ELSE
        RETURN 'Дорогая';
    END IF;
END;
$$;
```

```sql
SELECT title, price, book_price_category(price) AS price_category
FROM books
ORDER BY id;
```

Книги дешевле 1000 относятся к недорогим, от 1000 до 1200 включительно — к средней категории, дороже 1200 — к дорогим.

![Результат IF](img/13.png)

## 6. CASE

### Определение категории остатка на складе

```sql
CREATE OR REPLACE FUNCTION stock_category(p_stock INT)
RETURNS VARCHAR
LANGUAGE plpgsql
AS $$
DECLARE
    category VARCHAR;
BEGIN
    category := CASE
        WHEN p_stock = 0 THEN 'Нет в наличии'
        WHEN p_stock < 5 THEN 'Мало'
        ELSE 'В наличии'
    END;

    RETURN category;
END;
$$;
```

```sql
SELECT title, stock_quantity, stock_category(stock_quantity) AS category
FROM books
ORDER BY id;
```

В зависимости от остатка функция присваивает книге одну из трёх категорий.

![Результат CASE](img/14.png)

## 7. WHILE

### Расчёт стоимости нескольких экземпляров книги в цикле

```sql
DO $$
DECLARE
    book_price NUMERIC;
    total NUMERIC := 0;
    i INT := 1;
BEGIN
    SELECT price INTO book_price FROM books WHERE id = 3;

    -- На каждой итерации прибавляем стоимость одного экземпляра
    WHILE i <= 3 LOOP
        total := total + book_price;
        RAISE NOTICE 'Экземпляр %, сумма: %', i, total;
        i := i + 1;
    END LOOP;
END;
$$ LANGUAGE plpgsql;
```

Цикл выполняется три раза. При цене книги 1100 сумма последовательно принимает значения 1100, 2200 и 3300.

![Результат WHILE](img/15.png)

## 8. EXCEPTION

### Обработка ошибки при повторном добавлении позиции заказа

```sql
DO $$
BEGIN
    -- Пытаемся повторно вставить уже существующую позицию заказа
    INSERT INTO order_items (order_id, book_id, quantity, price)
    SELECT order_id, book_id, quantity, price
    FROM order_items
    WHERE order_id = 1 AND book_id = 1;
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'Такая книга уже есть в заказе';
END;
$$ LANGUAGE plpgsql;
```

В таблице `order_items` пара `order_id` и `book_id` является первичным ключом. При повторной вставке возникает нарушение уникальности. Блок EXCEPTION перехватывает ошибку и выводит сообщение, не добавляя дубликат.

![Результат EXCEPTION](img/16.png)

## 9. RAISE

### Предупреждение о запросе недопустимого количества книг

```sql
DO $$
DECLARE
    requested_quantity INT := 0;
BEGIN
    IF requested_quantity <= 0 THEN
        RAISE WARNING 'Количество книг должно быть больше нуля';
    END IF;
END;
$$ LANGUAGE plpgsql;
```

RAISE WARNING выводит предупреждение о некорректном количестве, но не прерывает выполнение блока.

![Результат RAISE](img/17.png)

## Выводы

Процедуры вызываются через CALL и позволяют объединять несколько операций с данными. Например, при добавлении книги 
в заказ одновременно обновляется его общая стоимость. Функции возвращают значения, которые можно использовать в SELECT. 
Переменные позволяют сохранять промежуточные результаты запросов, IF и CASE — выбирать действие в зависимости от условия, 
WHILE — повторять операции. Блок DO подходит для разовых задач. EXCEPTION позволяет обработать ошибку,
а RAISE — вывести сообщение или предупреждение.
