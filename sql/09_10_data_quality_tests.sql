USE olist_dwh;
GO

SET NOCOUNT ON;

IF OBJECT_ID('tempdb..#DQResults') IS NOT NULL
    DROP TABLE #DQResults;

CREATE TABLE #DQResults
(
    test_id INT,
    test_name VARCHAR(150),
    failed_rows BIGINT,
    details VARCHAR(500)
);

------------------------------------------------------------
-- TEST 1: BRONZE ROW COUNTS MATCH SOURCE CSV COUNTS
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    1,
    'Bronze row counts match source CSVs',
    SUM(CASE WHEN actual_rows <> expected_rows THEN 1 ELSE 0 END),
    'Checks all nine Bronze table row counts'
FROM
(
    SELECT 'customers' AS table_name,
           COUNT_BIG(*) AS actual_rows,
           CAST(99441 AS BIGINT) AS expected_rows
    FROM OLIST_Stg.bronze.customers

    UNION ALL
    SELECT 'geolocation', COUNT_BIG(*), 1000163
    FROM OLIST_Stg.bronze.geolocation

    UNION ALL
    SELECT 'order_items', COUNT_BIG(*), 112650
    FROM OLIST_Stg.bronze.order_items

    UNION ALL
    SELECT 'order_payments', COUNT_BIG(*), 103886
    FROM OLIST_Stg.bronze.order_payments

    UNION ALL
    SELECT 'order_reviews', COUNT_BIG(*), 99224
    FROM OLIST_Stg.bronze.order_reviews

    UNION ALL
    SELECT 'orders', COUNT_BIG(*), 99441
    FROM OLIST_Stg.bronze.orders

    UNION ALL
    SELECT 'product_category_translation', COUNT_BIG(*), 71
    FROM OLIST_Stg.bronze.product_category_translation

    UNION ALL
    SELECT 'products', COUNT_BIG(*), 32951
    FROM OLIST_Stg.bronze.products

    UNION ALL
    SELECT 'sellers', COUNT_BIG(*), 3095
    FROM OLIST_Stg.bronze.sellers
) AS BronzeCounts;

------------------------------------------------------------
-- TEST 2: NO DUPLICATE REVIEW IDs IN SILVER
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    2,
    'No duplicate review IDs',
    COUNT_BIG(*),
    'Duplicate review_id groups in Silver'
FROM
(
    SELECT review_id
    FROM silver.order_reviews
    GROUP BY review_id
    HAVING COUNT(*) > 1
) AS Duplicates;

------------------------------------------------------------
-- TEST 3: ONE ROW PER GEOLOCATION ZIP PREFIX
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    3,
    'One row per geolocation ZIP prefix',
    COUNT_BIG(*),
    'Duplicate ZIP prefix groups in Silver'
FROM
(
    SELECT zip_code_prefix
    FROM silver.geolocation
    GROUP BY zip_code_prefix
    HAVING COUNT(*) > 1
) AS Duplicates;

------------------------------------------------------------
-- TEST 4: NO NULL BUSINESS KEYS IN GOLD DIMENSIONS
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    4,
    'No NULL business keys in dimensions',
    (
        SELECT COUNT_BIG(*)
        FROM gold.dim_customer
        WHERE customer_id IS NULL
           OR customer_unique_id IS NULL
    )
    +
    (
        SELECT COUNT_BIG(*)
        FROM gold.dim_product
        WHERE product_id IS NULL
    )
    +
    (
        SELECT COUNT_BIG(*)
        FROM gold.dim_seller
        WHERE seller_id IS NULL
    )
    +
    (
        SELECT COUNT_BIG(*)
        FROM gold.dim_date
        WHERE full_date IS NULL
    ),
    'NULL business keys across four Gold dimensions';

------------------------------------------------------------
-- TEST 5: UNIQUE SURROGATE KEYS IN GOLD DIMENSIONS
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    5,
    'Unique surrogate keys in dimensions',
    (
        SELECT COUNT_BIG(*)
        FROM
        (
            SELECT customer_key
            FROM gold.dim_customer
            GROUP BY customer_key
            HAVING COUNT(*) > 1
        ) AS D
    )
    +
    (
        SELECT COUNT_BIG(*)
        FROM
        (
            SELECT product_key
            FROM gold.dim_product
            GROUP BY product_key
            HAVING COUNT(*) > 1
        ) AS D
    )
    +
    (
        SELECT COUNT_BIG(*)
        FROM
        (
            SELECT seller_key
            FROM gold.dim_seller
            GROUP BY seller_key
            HAVING COUNT(*) > 1
        ) AS D
    )
    +
    (
        SELECT COUNT_BIG(*)
        FROM
        (
            SELECT date_key
            FROM gold.dim_date
            GROUP BY date_key
            HAVING COUNT(*) > 1
        ) AS D
    ),
    'Duplicate surrogate key groups across dimensions';

------------------------------------------------------------
-- TEST 6: NO ORPHAN FOREIGN KEYS IN GOLD FACTS
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    6,
    'No orphan foreign keys in facts',

    -- Sales foreign keys
    (SELECT COUNT_BIG(*)
     FROM gold.fact_sales f
     LEFT JOIN gold.dim_customer d
         ON f.customer_key = d.customer_key
     WHERE d.customer_key IS NULL)

    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_sales f
     LEFT JOIN gold.dim_product d
         ON f.product_key = d.product_key
     WHERE d.product_key IS NULL)

    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_sales f
     LEFT JOIN gold.dim_seller d
         ON f.seller_key = d.seller_key
     WHERE d.seller_key IS NULL)

    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_sales f
     LEFT JOIN gold.dim_date d
         ON f.order_date_key = d.date_key
     WHERE d.date_key IS NULL)

    -- Payment foreign keys
    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_payments f
     LEFT JOIN gold.dim_customer d
         ON f.customer_key = d.customer_key
     WHERE d.customer_key IS NULL)

    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_payments f
     LEFT JOIN gold.dim_date d
         ON f.order_date_key = d.date_key
     WHERE d.date_key IS NULL)

    -- Review foreign keys
    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_reviews f
     LEFT JOIN gold.dim_customer d
         ON f.customer_key = d.customer_key
     WHERE d.customer_key IS NULL)

    +
    (SELECT COUNT_BIG(*)
     FROM gold.fact_reviews f
     LEFT JOIN gold.dim_date d
         ON f.order_date_key = d.date_key
     WHERE d.date_key IS NULL),

    'Missing dimension references across all three fact tables';

------------------------------------------------------------
-- TEST 7: SALES PRICE TOTAL RECONCILIATION
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    7,
    'Sales price totals reconcile with Silver',
    CASE
        WHEN ABS(s.silver_total - g.gold_total) > 0.01
            THEN 1
        ELSE 0
    END,
    'Silver total: ' + CAST(s.silver_total AS VARCHAR(40))
    + '; Gold total: ' + CAST(g.gold_total AS VARCHAR(40))
FROM
(
    SELECT COALESCE(SUM(price), 0) AS silver_total
    FROM silver.order_items
) s
CROSS JOIN
(
    SELECT COALESCE(SUM(price), 0) AS gold_total
    FROM gold.fact_sales
) g;

------------------------------------------------------------
-- TEST 8: PAYMENT TOTAL RECONCILIATION
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    8,
    'Payment totals reconcile with Silver',
    CASE
        WHEN ABS(s.silver_total - g.gold_total) > 0.01
            THEN 1
        ELSE 0
    END,
    'Silver total: ' + CAST(s.silver_total AS VARCHAR(40))
    + '; Gold total: ' + CAST(g.gold_total AS VARCHAR(40))
FROM
(
    SELECT COALESCE(SUM(payment_value), 0) AS silver_total
    FROM silver.order_payments
) s
CROSS JOIN
(
    SELECT COALESCE(SUM(payment_value), 0) AS gold_total
    FROM gold.fact_payments
) g;

------------------------------------------------------------
-- TEST 9: ONE CURRENT CUSTOMER VERSION PER CUSTOMER
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    9,
    'One current customer version per customer_unique_id',
    COUNT_BIG(*),
    'Customer groups without exactly one current version'
FROM
(
    SELECT customer_unique_id
    FROM gold.dim_customer
    GROUP BY customer_unique_id
    HAVING SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) <> 1
) AS CustomerVersions;

------------------------------------------------------------
-- TEST 10: NO NEGATIVE PRICES OR FREIGHT VALUES
------------------------------------------------------------

INSERT INTO #DQResults
SELECT
    10,
    'No negative prices or freight values',
    COUNT_BIG(*),
    'Negative price or freight values in Silver order items'
FROM silver.order_items
WHERE price < 0
   OR freight_value < 0;

------------------------------------------------------------
-- FINAL DATA QUALITY REPORT
------------------------------------------------------------

SELECT
    test_id,
    test_name,
    failed_rows,
    CASE
        WHEN failed_rows = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS test_status,
    details
FROM #DQResults
ORDER BY test_id;

------------------------------------------------------------
-- FAIL THE SCRIPT IF ANY TEST FAILS
------------------------------------------------------------

IF EXISTS
(
    SELECT 1
    FROM #DQResults
    WHERE failed_rows > 0
)
BEGIN
    THROW 51000, 'Data quality validation failed. Review the test results.', 1;
END;

PRINT 'All 10 data quality tests passed.';
GO
