EXPLAIN
SELECT * FROM hw11.index_test
WHERE price > 99.50;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM hw11.index_test
WHERE price > 99.50;

EXPLAIN
SELECT * FROM hw11.index_test
WHERE product_code = 'SKU-150000';

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM hw11.index_test
WHERE product_code = 'SKU-150000';

EXPLAIN
SELECT * FROM hw11.index_test
WHERE customer_email LIKE '%000042@shop.test';

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM hw11.index_test
WHERE customer_email LIKE '%000042@shop.test';

EXPLAIN
SELECT * FROM hw11.index_test
WHERE customer_email LIKE 'user000042%';

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM hw11.index_test
WHERE customer_email LIKE 'user000042%';
