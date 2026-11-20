# HW8. Транзакции

## Подготовка

Все эксперименты выполняются на базе BookStore.

```sql
SELECT current_database(), pg_backend_pid();
```
![Результат 1, шаг 1](img/1_0.png)

![Результат 1, шаг 2](img/2_0.png)


## 1. Базовые операции

### 1.1 COMMIT — сценарий 1

```sql
BEGIN;

INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 1, price
FROM books
WHERE id = 3;

UPDATE orders
SET total_amount = total_amount + 1 * (
    SELECT price FROM books WHERE id = 3
)
WHERE id = 1;

COMMIT;
```

```sql
SELECT * FROM order_items
WHERE order_id = 1 AND book_id = 3;

SELECT total_amount FROM orders
WHERE id = 1;
```

**Ожидаемый результат:** Позиция и увеличение суммы заказа сохранены.

![Результат 1, шаг 1](img/1_1.png)

![Результат 1, шаг 2](img/1_2.png)

**Восстановление после скриншотов**

```sql
BEGIN;

UPDATE orders
SET total_amount = total_amount - (
    SELECT quantity * price
    FROM order_items
    WHERE order_id = 1 AND book_id = 3
)
WHERE id = 1;

DELETE FROM order_items
WHERE order_id = 1 AND book_id = 3;

COMMIT;
```

### 1.2 COMMIT — сценарий 2

```sql
BEGIN;
INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 2, price FROM books WHERE id = 4;
UPDATE orders SET total_amount = total_amount + 2 * (SELECT price FROM books WHERE id = 4) WHERE id = 1;
COMMIT;
```

```sql
SELECT * FROM order_items WHERE order_id = 1 AND book_id = 4;

SELECT total_amount FROM orders WHERE id = 1;
```

**Результат (ожидаемый):** В заказ №1 добавляются два экземпляра книги №4. Сумма заказа увеличивается на 2400.

![Результат 2, шаг 1](img/2_1.png)

![Результат 2, шаг 2](img/2_2.png)

**Восстановление данных**

```sql
BEGIN;
UPDATE orders SET total_amount = total_amount - (SELECT quantity * price FROM order_items WHERE order_id = 1 AND book_id = 4) WHERE id = 1 AND EXISTS (SELECT 1 FROM order_items WHERE order_id = 1 AND book_id = 4);
DELETE FROM order_items WHERE order_id = 1 AND book_id = 4;
COMMIT;
```

### 1.3 ROLLBACK — сценарий 1

```sql
BEGIN;
INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 1, price FROM books WHERE id = 3;
UPDATE orders SET total_amount = total_amount + 1 * (SELECT price FROM books WHERE id = 3) WHERE id = 1;
ROLLBACK;
```

```sql
SELECT * FROM order_items WHERE order_id = 1 AND book_id = 3;

SELECT total_amount FROM orders WHERE id = 1;
```

**Результат (ожидаемый):** После ROLLBACK новой позиции нет, сумма заказа не меняется.

![Результат 3, шаг 1](img/3_1.png)

![Результат 3, шаг 2](img/3_2.png)

### 1.4 ROLLBACK — сценарий 2

```sql
BEGIN;
INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 2, price FROM books WHERE id = 4;
UPDATE orders SET total_amount = total_amount + 2 * (SELECT price FROM books WHERE id = 4) WHERE id = 1;
ROLLBACK;
```

```sql
SELECT * FROM order_items WHERE order_id = 1 AND book_id = 4;

SELECT total_amount FROM orders WHERE id = 1;
```

**Результат (ожидаемый):** После ROLLBACK новой позиции нет, сумма заказа не меняется.

![Результат 4, шаг 1](img/4_1.png)

![Результат 4, шаг 2](img/4_2.png)

### 1.5 Ошибка в транзакции — сценарий 1

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 1;
```

**Запрос с ошибкой**

```sql
-- Намеренная ошибка
SELECT 1 / 0;
```

**Откат транзакции**

```sql
ROLLBACK;
SELECT id, price FROM books WHERE id = 1;
```

**Результат (ожидаемый):** Деление на ноль переводит транзакцию в состояние ошибки. После ROLLBACK цена возвращается к исходной.

![Результат 5, шаг 1](img/5_1.png)

![Результат 5, шаг 2](img/5_2.png)

### 1.6 Ошибка в транзакции — сценарий 2

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 2;
```

**Запрос с ошибкой**

```sql
-- Намеренная ошибка
SELECT 1 / 0;
```

**Откат транзакции**

```sql
ROLLBACK;
SELECT id, price FROM books WHERE id = 2;
```

**Результат (ожидаемый):** Деление на ноль переводит транзакцию в состояние ошибки. После ROLLBACK цена возвращается к исходной.

![Результат 6, шаг 1](img/6_1.png)

![Результат 6, шаг 2](img/6_2.png)

## 2. Уровни изоляции

### 2.1 Грязное чтение — READ UNCOMMITTED

**Шаг 1 — T1**

```sql
BEGIN;
SELECT id, price FROM books WHERE id = 1;
UPDATE books SET price = price + 100 WHERE id = 1;
SELECT id, price FROM books WHERE id = 1;
```

**Шаг 2 — T2**

```sql
BEGIN ISOLATION LEVEL READ UNCOMMITTED;
SELECT id, price FROM books WHERE id = 1;
```

**Результат (ожидаемый):** T2 видит исходную цену, а не незафиксированное изменение T1. Грязного чтения нет.

![Результат 7, шаг 1](img/7_1.png)

![Результат 7, шаг 2](img/7_2.png)

**Шаг 3 — T1**

```sql
ROLLBACK;
```

**Шаг 4 — T2**

```sql
COMMIT;
```

### 2.2 Грязное чтение — READ COMMITTED

**Шаг 1 — T1**

```sql
BEGIN;
SELECT id, price FROM books WHERE id = 2;
UPDATE books SET price = price + 100 WHERE id = 2;
SELECT id, price FROM books WHERE id = 2;
```

**Шаг 2 — T2**

```sql
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT id, price FROM books WHERE id = 2;
```

**Результат (ожидаемый):** T2 видит исходную цену, а не незафиксированное изменение T1. Грязного чтения нет.

![Результат 8, шаг 1](img/8_1.png)

![Результат 8, шаг 2](img/8_2.png)

**Шаг 3 — T1**

```sql
ROLLBACK;
```

**Шаг 4 — T2**

```sql
COMMIT;
```

### 2.3 READ COMMITTED — повторное чтение

**Шаг 1 — T1**

```sql
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT id, price FROM books WHERE id = 1;
```

**Шаг 2 — T2**

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 1;
COMMIT;
SELECT id, price FROM books WHERE id = 1;
```

**Шаг 3 — T1**

```sql
SELECT id, price FROM books WHERE id = 1;
```

**Результат (ожидаемый):** Повторный SELECT в T1 видит цену, изменённую и зафиксированную в T2. Это неповторяющееся чтение.

![Результат 9, шаг 1](img/9_1.png)

![Результат 9, шаг 2](img/9_2.png)

![Результат 9, шаг 3](img/9_3.png)

**Шаг 4 — T1**

```sql
COMMIT;
```

**Шаг 5 — T2, восстановление**

```sql
UPDATE books SET price = price - 100 WHERE id = 1;
```

### 2.4 READ COMMITTED — повторное чтение

**Шаг 1 — T1**

```sql
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT id, price FROM books WHERE id = 2;
```

**Шаг 2 — T2**

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 2;
COMMIT;
SELECT id, price FROM books WHERE id = 2;
```

**Шаг 3 — T1**

```sql
SELECT id, price FROM books WHERE id = 2;
```

**Результат (ожидаемый):** Повторный SELECT в T1 видит цену, изменённую и зафиксированную в T2. Это неповторяющееся чтение.

![Результат 10, шаг 1](img/10_1.png)

![Результат 10, шаг 2](img/10_2.png)

![Результат 10, шаг 3](img/10_3.png)

**Шаг 4 — T1**

```sql
COMMIT;
```

**Шаг 5 — T2, восстановление**

```sql
UPDATE books SET price = price - 100 WHERE id = 2;
```

### 2.5 REPEATABLE READ — повторное чтение

**Шаг 1 — T1**

```sql
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT id, price FROM books WHERE id = 1;
```

**Шаг 2 — T2**

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 1;
COMMIT;
SELECT id, price FROM books WHERE id = 1;
```

**Шаг 3 — T1**

```sql
SELECT id, price FROM books WHERE id = 1;
```

**Результат (ожидаемый):** Второе чтение показывает прежнюю цену, поскольку снимок данных не изменился.

![Результат 11, шаг 1](img/11_1.png)

![Результат 11, шаг 2](img/11_2.png)

![Результат 11, шаг 3](img/11_3.png)

**Шаг 4 — T1**

```sql
COMMIT;
```

**Шаг 5 — T2, восстановление**

```sql
UPDATE books SET price = price - 100 WHERE id = 1;
```

### 2.6 REPEATABLE READ — проверка фантомного чтения

**Шаг 1 — T1**

```sql
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT * FROM order_items WHERE order_id = 1;
```

**Шаг 2 — T2**

```sql
BEGIN;
INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 1, price FROM books WHERE id = 3;
UPDATE orders SET total_amount = total_amount + 1100 WHERE id = 1;
COMMIT;
SELECT * FROM order_items WHERE order_id = 1;
```

**Шаг 3 — T1**

```sql
SELECT * FROM order_items WHERE order_id = 1;
```

**Результат (ожидаемый):** Новая позиция видна в T2, но отсутствует в повторной выборке T1. В PostgreSQL фантомного 
чтения на этом уровне нет.

![Результат 12, шаг 1](img/12_1.png)

![Результат 12, шаг 2](img/12_2.png)

![Результат 12, шаг 3](img/12_3.png)

**Шаг 4 — T1**

```sql
COMMIT;
```

**Шаг 5 — T2, восстановление**

```sql
BEGIN;
UPDATE orders SET total_amount = total_amount - 1100
WHERE id = 1 AND EXISTS (SELECT 1 FROM order_items WHERE order_id = 1 AND book_id = 3);
DELETE FROM order_items WHERE order_id = 1 AND book_id = 3;
COMMIT;
```

### 2.7 SERIALIZABLE — конфликт при вставке одинаковых данных

**Шаг 1 — T1**

```sql
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM order_items WHERE order_id = 1 AND book_id = 3;
```

**Шаг 2 — T2**

```sql
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM order_items WHERE order_id = 1 AND book_id = 3;
```

**Шаг 3 — T1**

```sql
INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 1, price FROM books WHERE id = 3;
UPDATE orders SET total_amount = total_amount + 1100 WHERE id = 1;
COMMIT;
```

**Шаг 4 — T2**

```sql
INSERT INTO order_items (order_id, book_id, quantity, price)
SELECT 1, id, 1, price FROM books WHERE id = 3;
```

**Шаг 5 — T2 (только если INSERT прошёл)**

```sql
COMMIT;
```

**Результат (ожидаемый):** Обе транзакции прочитали отсутствие позиции. Вторая должна получить ошибку сериализации
либо нарушение уникальности, поскольку пара (order_id, book_id) является первичным ключом. Ошибка возможна на INSERT 
или COMMIT.

![Результат 13, шаг 1](img/13_1.png)

![Результат 13, шаг 2](img/13_2.png)

![Результат 13, шаг 3](img/13_3.png)

**T2 — если произошла ошибка**

```sql
ROLLBACK;
```

**Восстановление после завершения обеих транзакций**

```sql
BEGIN;
UPDATE orders SET total_amount = total_amount - 1100
WHERE id = 1 AND EXISTS (SELECT 1 FROM order_items WHERE order_id = 1 AND book_id = 3);
DELETE FROM order_items WHERE order_id = 1 AND book_id = 3;
COMMIT;
```

### 2.8 SERIALIZABLE — конфликт обновления и повтор транзакции

**Шаг 1 — T1**

```sql
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT price FROM books WHERE id = 1;
```

**Шаг 2 — T2**

```sql
BEGIN ISOLATION LEVEL SERIALIZABLE;
UPDATE books SET price = price + 100 WHERE id = 1;
COMMIT;
```

**Шаг 3 — T1**

```sql
UPDATE books SET price = price + 50 WHERE id = 1;
```

**Шаг 4 — T1, после скриншота ошибки**

```sql
ROLLBACK;
```

**Шаг 5 — T1, повтор**

```sql
BEGIN ISOLATION LEVEL SERIALIZABLE;
UPDATE books SET price = price + 50 WHERE id = 1;
COMMIT;
SELECT price FROM books WHERE id = 1;
```

**Результат (ожидаемый):** Первое обновление T1 отклонено: could not serialize access due to concurrent update.
Повторная транзакция успешна; цена увеличена на 150 относительно исходной.

![Результат 14, шаг 1](img/14_1.png)

![Результат 14, шаг 2](img/14_2.png)

![Результат 14, шаг 3](img/14_3.png)

**Восстановление**

```sql
UPDATE books SET price = price - 150 WHERE id = 1;
```

## 3. SAVEPOINT

### 3.1 Откат к одной точке сохранения

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 1;
-- Сохраняем изменения первой книги
SAVEPOINT sp1;
UPDATE books SET price = price + 200 WHERE id = 2;
ROLLBACK TO -- Сохраняем изменения первой книги
SAVEPOINT sp1;
COMMIT;
SELECT id, price FROM books WHERE id IN (1, 2);
```

**Результат (ожидаемый):** Цена первой книги увеличилась на 100, второй не изменилась.

![Результат 15, шаг 1](img/15_1.png)

**Восстановление**

```sql
UPDATE books SET price = price - 100 WHERE id = 1;
```

### 3.2 Две точки сохранения

```sql
BEGIN;
UPDATE books SET price = price + 100 WHERE id = 1;
-- Сохраняем изменения первой книги
SAVEPOINT sp1;
UPDATE books SET price = price + 200 WHERE id = 2;
-- Сохраняем изменения обеих книг
SAVEPOINT sp2;
UPDATE books SET price = price + 300 WHERE id = 1;
ROLLBACK TO -- Сохраняем изменения обеих книг
SAVEPOINT sp2;
SELECT id, price FROM books WHERE id IN (1, 2);
```

```sql
ROLLBACK TO -- Сохраняем изменения первой книги
SAVEPOINT sp1;
SELECT id, price FROM books WHERE id IN (1, 2);
```

```sql
COMMIT;
```

**Результат (ожидаемый):** После отката к sp2 остаются прибавки 100 и 200. После отката к sp1 остаётся только прибавка 
100 к первой книге.

![Результат 16, шаг 1](img/16_1.png)

![Результат 16, шаг 2](img/16_2.png)

**Восстановление**

```sql
UPDATE books SET price = price - 100 WHERE id = 1;
```

## Выводы

При добавлении книги в заказ важно одновременно изменить его общую стоимость. COMMIT сохраняет обе операции, а ROLLBACK 
отменяет их. Если внутри транзакции возникает ошибка, её необходимо откатить.

В PostgreSQL READ UNCOMMITTED работает так же, как READ COMMITTED: незавершённые изменения другой транзакции не видны.
При READ COMMITTED цена книги может измениться между двумя SELECT. При REPEATABLE READ повторные запросы работают с 
одним снимком данных, поэтому не видят ни новой цены, ни добавленной позиции заказа. SERIALIZABLE обеспечивает результат,
эквивалентный последовательному выполнению транзакций; при конфликте транзакцию приходится повторять.

SAVEPOINT позволяет отменить изменение цены одной книги, не отменяя изменения, сделанные до точки сохранения.


