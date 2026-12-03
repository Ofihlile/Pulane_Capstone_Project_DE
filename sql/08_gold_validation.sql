
USE olist_dwh;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- TEST 1: DIMENSION ROW COUNTS AND UNIQUE KEYS
------------------------------------------------------------

SELECT
    'dim_customer' AS table_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_key) AS unique_keys
FROM gold.dim_customer

UNION ALL

SELECT 'dim_product', COUNT(*), COUNT(DISTINCT product_key)
FROM gold.dim_product

UNION ALL

SELECT 'dim_seller', COUNT(*), COUNT(DISTINCT seller_key)
FROM gold.dim_seller

UNION ALL

SELECT 'dim_date', COUNT(*), COUNT(DISTINCT date_key)
FROM gold.dim_date;

------------------------------------------------------------
-- TEST 2: UNKNOWN ROWS
------------------------------------------------------------

SELECT 'dim_customer' AS table_name, COUNT(*) AS unknown_rows
FROM gold.dim_customer WHERE customer_key = -1

UNION ALL

SELECT 'dim_product', COUNT(*)
FROM gold.dim_product WHERE product_key = -1

UNION ALL

SELECT 'dim_seller', COUNT(*)
FROM gold.dim_seller WHERE seller_key = -1

UNION ALL

SELECT 'dim_date', COUNT(*)
FROM gold.dim_date WHERE date_key = -1;

------------------------------------------------------------
-- TEST 3: DATE DIMENSION RANGE
------------------------------------------------------------

SELECT
    MIN(full_date) AS first_date,
    MAX(full_date) AS last_date,
    COUNT(*) AS total_dates
FROM gold.dim_date
WHERE date_key <> -1;

------------------------------------------------------------
-- TEST 4: NULL BUSINESS KEYS
------------------------------------------------------------

SELECT 'dim_customer' AS dimension_name, COUNT(*) AS invalid_rows
FROM gold.dim_customer
WHERE customer_key <> -1
  AND (
      customer_id IS NULL
      OR customer_unique_id IS NULL
  )

UNION ALL

SELECT 'dim_product', COUNT(*)
FROM gold.dim_product
WHERE product_key <> -1
  AND product_id IS NULL

UNION ALL

SELECT 'dim_seller', COUNT(*)
FROM gold.dim_seller
WHERE seller_key <> -1
  AND seller_id IS NULL

UNION ALL

SELECT 'dim_date', COUNT(*)
FROM gold.dim_date
WHERE date_key <> -1
  AND full_date IS NULL;

------------------------------------------------------------
-- TEST 5: CUSTOMER SCD TYPE 2
------------------------------------------------------------

SELECT
    COUNT(*) AS customers_with_invalid_current_count
FROM
(
    SELECT customer_unique_id
    FROM gold.dim_customer
    WHERE customer_key <> -1
    GROUP BY customer_unique_id
    HAVING SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) <> 1
) x;

SELECT
    COUNT(*) AS invalid_date_ranges
FROM gold.dim_customer
WHERE effective_date > expiry_date;

------------------------------------------------------------
-- TEST 6: FACT SALES REFERENTIAL INTEGRITY
------------------------------------------------------------

SELECT
    'fact_sales - customer' AS test_name,
    COUNT(*) AS orphan_rows
FROM gold.fact_sales f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_sales - product', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_product d
    ON f.product_key = d.product_key
WHERE d.product_key IS NULL

UNION ALL

SELECT 'fact_sales - seller', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_seller d
    ON f.seller_key = d.seller_key
WHERE d.seller_key IS NULL

UNION ALL

SELECT 'fact_sales - date', COUNT(*)
FROM gold.fact_sales f
LEFT JOIN gold.dim_date d
    ON f.order_date_key = d.date_key
WHERE d.date_key IS NULL;

------------------------------------------------------------
-- TEST 7: FACT PAYMENTS REFERENTIAL INTEGRITY
------------------------------------------------------------

SELECT
    'fact_payments - customer' AS test_name,
    COUNT(*) AS orphan_rows
FROM gold.fact_payments f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_payments - date', COUNT(*)
FROM gold.fact_payments f
LEFT JOIN gold.dim_date d
    ON f.order_date_key = d.date_key
WHERE d.date_key IS NULL;

------------------------------------------------------------
-- TEST 8: FACT REVIEWS REFERENTIAL INTEGRITY
------------------------------------------------------------

SELECT
    'fact_reviews - customer' AS test_name,
    COUNT(*) AS orphan_rows
FROM gold.fact_reviews f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_reviews - date', COUNT(*)
FROM gold.fact_reviews f
LEFT JOIN gold.dim_date d
    ON f.order_date_key = d.date_key
WHERE d.date_key IS NULL;

------------------------------------------------------------
-- TEST 9: FACT SALES RECONCILIATION
------------------------------------------------------------

SELECT
    (SELECT COUNT(*) FROM silver.order_items) AS silver_rows,
    (SELECT COUNT(*) FROM gold.fact_sales) AS gold_rows,
    (SELECT SUM(price) FROM silver.order_items) AS silver_sales,
    (SELECT SUM(price) FROM gold.fact_sales) AS gold_sales,
    (SELECT SUM(freight_value) FROM silver.order_items) AS silver_freight,
    (SELECT SUM(freight_value) FROM gold.fact_sales) AS gold_freight;

------------------------------------------------------------
-- TEST 10: FACT PAYMENTS RECONCILIATION
------------------------------------------------------------

SELECT
    (SELECT COUNT(*) FROM silver.order_payments) AS silver_rows,
    (SELECT COUNT(*) FROM gold.fact_payments) AS gold_rows,
    (SELECT SUM(payment_value) FROM silver.order_payments)
        AS silver_payment_total,
    (SELECT SUM(payment_value) FROM gold.fact_payments)
        AS gold_payment_total;

------------------------------------------------------------
-- TEST 11: FACT REVIEWS RECONCILIATION
------------------------------------------------------------

SELECT
    (SELECT COUNT(DISTINCT review_id)
     FROM silver.order_reviews) AS silver_unique_reviews,

    (SELECT COUNT(*) FROM gold.fact_reviews) AS gold_reviews,

    (SELECT COUNT(DISTINCT review_id)
     FROM gold.fact_reviews) AS gold_unique_reviews;

------------------------------------------------------------
-- TEST 12: NEGATIVE SALES VALUES IN SILVER
------------------------------------------------------------

SELECT
    SUM(CASE WHEN price < 0 THEN 1 ELSE 0 END)
        AS negative_prices,

    SUM(CASE WHEN freight_value < 0 THEN 1 ELSE 0 END)
        AS negative_freight

FROM silver.order_items;

------------------------------------------------------------
-- TEST 13: DUPLICATE FACT GRAIN
------------------------------------------------------------

SELECT
    order_id,
    order_item_id,
    COUNT(*) AS duplicate_count
FROM gold.fact_sales
GROUP BY order_id, order_item_id
HAVING COUNT(*) > 1;

SELECT
    order_id,
    payment_sequential,
    COUNT(*) AS duplicate_count
FROM gold.fact_payments
GROUP BY order_id, payment_sequential
HAVING COUNT(*) > 1;

SELECT
    review_id,
    COUNT(*) AS duplicate_count
FROM gold.fact_reviews
GROUP BY review_id
HAVING COUNT(*) > 1;
