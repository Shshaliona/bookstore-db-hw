# HW11. Индексы PostgreSQL

## 1. Подготовка

Создана таблица `hw11.index_test` с 350 000 строк. Выполнен `ANALYZE`.

## 2. Без индексов

Для каждого запроса выполнены `EXPLAIN` и `EXPLAIN (ANALYZE, BUFFERS)`.

| № | Условие |
|---|---|
| 1 | `price > 99.50` |
| 2 | `product_code = 'SKU-150000'` |
| 3 | `customer_email LIKE '%000042@shop.test'` |
| 4 | `customer_email LIKE 'user000042%'` |

Во всех запросах использовался `Parallel Seq Scan`.

![Запрос 1, EXPLAIN](img/1_1.png)

![Запрос 1, EXPLAIN ANALYZE](img/1_2.png)

![Запрос 2, EXPLAIN](img/1_3.png)

![Запрос 2, EXPLAIN ANALYZE](img/1_4.png)

![Запрос 3, EXPLAIN](img/1_5.png)

![Запрос 3, EXPLAIN ANALYZE](img/1_6.png)

![Запрос 4, EXPLAIN](img/1_7.png)

![Запрос 4, EXPLAIN ANALYZE](img/1_8.png)

## 3. B-tree

Созданы индексы по цене, коду товара и адресу. Для поиска по началу адреса использован `text_pattern_ops`.

Индекс сработал в запросах 1, 2 и 4. В запросе 3 остался полный просмотр таблицы из-за `%` в начале шаблона.

![Запрос 1, EXPLAIN](img/2_1.png)

![Запрос 1, EXPLAIN ANALYZE](img/2_2.png)

![Запрос 2, EXPLAIN](img/2_3.png)

![Запрос 2, EXPLAIN ANALYZE](img/2_4.png)

![Запрос 3, EXPLAIN](img/2_5.png)

![Запрос 3, EXPLAIN ANALYZE](img/2_6.png)

![Запрос 4, EXPLAIN](img/2_7.png)

![Запрос 4, EXPLAIN ANALYZE](img/2_8.png)

## 4. Hash

Индексы B-tree удалены, те же запросы проверены с Hash. Hash работает только для равенства, поэтому индекс сработал только в запросе 2.

![Запрос 1, EXPLAIN](img/3_1.png)

![Запрос 1, EXPLAIN ANALYZE](img/3_2.png)

![Запрос 2, EXPLAIN](img/3_3.png)

![Запрос 2, EXPLAIN ANALYZE](img/3_4.png)

![Запрос 3, EXPLAIN](img/3_5.png)

![Запрос 3, EXPLAIN ANALYZE](img/3_6.png)

![Запрос 4, EXPLAIN](img/3_7.png)

![Запрос 4, EXPLAIN ANALYZE](img/3_8.png)

## 5. Сравнение

Цифры взяты со скриншотов pgAdmin. Строки и буферы указаны для всего запроса. Если счётчик буферов не отображался, в таблице стоит 0.

| Индексы | № | Сканирование | Строк (оценка) | Строк (факт) | Planning, мс | Execution, мс | shared hit | shared read |
|---|---:|---|---:|---:|---:|---:|---:|---:|
| Без индексов | 1 | Parallel Seq Scan | 1903 | 1715 | 0.289 | 29.031 | 3272 | 0 |
| Без индексов | 2 | Parallel Seq Scan | 1 | 1 | 0.112 | 35.042 | 3272 | 0 |
| Без индексов | 3 | Parallel Seq Scan | 35 | 35 | 0.171 | 34.333 | 3272 | 0 |
| Без индексов | 4 | Parallel Seq Scan | 35 | 35 | 0.164 | 29.198 | 3272 | 0 |
| B-tree | 1 | Bitmap Index Scan → Bitmap Heap Scan | 1903 | 1715 | 0.402 | 17.957 | 1304 | 5 |
| B-tree | 2 | Index Scan | 1 | 1 | 0.186 | 0.889 | 1 | 3 |
| B-tree | 3 | Parallel Seq Scan | 35 | 35 | 0.170 | 34.179 | 3272 | 0 |
| B-tree | 4 | Index Scan | 35 | 35 | 0.240 | 1.135 | 35 | 3 |
| Hash | 1 | Parallel Seq Scan | 1903 | 1715 | 0.261 | 30.100 | 3272 | 0 |
| Hash | 2 | Index Scan | 1 | 1 | 0.174 | 0.351 | 3 | 0 |
| Hash | 3 | Parallel Seq Scan | 35 | 35 | 0.169 | 32.098 | 3272 | 0 |
| Hash | 4 | Parallel Seq Scan | 35 | 35 | 0.168 | 30.029 | 3272 | 0 |

## 6. Составной индекс

После удаления Hash-индексов запрос с условием `customer_id = 42 AND price > 90.00` проверен до и после создания B-tree по `(customer_id, price)`.

| Вариант | Сканирование | Строк (оценка) | Строк (факт) | Planning, мс | Execution, мс | shared hit | shared read |
|---|---|---:|---:|---:|---:|---:|---:|
| Без индекса | Parallel Seq Scan | 4 | 4 | 0.144 | 29.109 | 3272 | 0 |
| С индексом | Bitmap Index Scan → Bitmap Heap Scan | 4 | 4 | 0.210 | 2.045 | 4 | 3 |

![Без составного индекса, EXPLAIN](img/4_1.png)

![Без составного индекса, EXPLAIN ANALYZE](img/4_2.png)

![С составным индексом, EXPLAIN](img/4_3.png)

![С составным индексом, EXPLAIN ANALYZE](img/4_4.png)

## 7. Вывод

B-tree ускорил три запроса из четырёх, Hash — один. Составной индекс ускорил поиск по клиенту и цене.
