CREATE SCHEMA hw11;

CREATE TABLE hw11.index_test (
    id INT NOT NULL,
    price NUMERIC(6, 2) NOT NULL,
    product_code TEXT NOT NULL,
    customer_email TEXT NOT NULL,
    customer_id INT NOT NULL
);

INSERT INTO hw11.index_test (id, price, product_code, customer_email, customer_id)
SELECT n,
       ((n * 37 + n / 10000 * 251) % 10000)::NUMERIC / 100,
       'SKU-' || lpad(n::TEXT, 6, '0'),
       'user' || lpad(((n - 1) % 10000 + 1)::TEXT, 6, '0') || '@shop.test',
       (n - 1) % 10000 + 1
FROM generate_series(1, 350000) AS series(n);

ANALYZE hw11.index_test;

SELECT COUNT(*) FROM hw11.index_test;
