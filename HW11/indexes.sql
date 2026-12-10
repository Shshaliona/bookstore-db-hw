-- 1. B-tree. Затем выполнить queries.sql.
CREATE INDEX index_test_price_btree ON hw11.index_test USING btree (price);
CREATE INDEX index_test_code_btree ON hw11.index_test USING btree (product_code);
CREATE INDEX index_test_email_btree ON hw11.index_test USING btree (customer_email text_pattern_ops);

-- 2. Hash. Затем выполнить queries.sql.
DROP INDEX hw11.index_test_price_btree, hw11.index_test_code_btree, hw11.index_test_email_btree;

CREATE INDEX index_test_price_hash ON hw11.index_test USING hash (price);
CREATE INDEX index_test_code_hash ON hw11.index_test USING hash (product_code);
CREATE INDEX index_test_email_hash ON hw11.index_test USING hash (customer_email);

-- 3. Составной индекс
DROP INDEX hw11.index_test_price_hash, hw11.index_test_code_hash, hw11.index_test_email_hash;

EXPLAIN
SELECT * FROM hw11.index_test
WHERE customer_id = 42 AND price > 90.00;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM hw11.index_test
WHERE customer_id = 42 AND price > 90.00;

CREATE INDEX index_test_customer_price_btree ON hw11.index_test USING btree (customer_id, price);

EXPLAIN
SELECT * FROM hw11.index_test
WHERE customer_id = 42 AND price > 90.00;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM hw11.index_test
WHERE customer_id = 42 AND price > 90.00;
