----customer table
USE olist_dwh;
GO

IF OBJECT_ID('gold.dim_customer', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_customer
    (
        customer_key INT IDENTITY(1,1) PRIMARY KEY,

        customer_id VARCHAR(50) NOT NULL,
        customer_unique_id VARCHAR(50) NOT NULL,

        zip_code_prefix CHAR(5) NULL,
        city VARCHAR(100) NULL,
        state CHAR(2) NULL,

        effective_date DATE NOT NULL,
        expiry_date DATE NOT NULL,
        is_current BIT NOT NULL
    );
END
GO

Use olist_dwh
Drop table gold.dim_customer
Drop table gold.dim_product
Drop table gold.dim_seller
Drop table gold.dim_date
Drop table gold.fact_order_items
Drop table gold.fact_orders
Drop table gold.fact_payments
Drop table gold.fact_reviews

---Customer data initial load
INSERT INTO gold.dim_customer
(
    customer_id,
    customer_unique_id,
    zip_code_prefix,
    city,
    state,
    effective_date,
    expiry_date,
    is_current
)
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state,

    CAST(GETDATE() AS DATE) AS effective_date,

    '9999-12-31' AS expiry_date,

    1 AS is_current
FROM silver.customers;

--Check data
SELECT COUNT(*)
FROM silver.customers;

SELECT COUNT(*)
FROM gold.dim_customer;

SELECT TOP 10 *
FROM gold.dim_customer;

---Second gold dimension
USE olist_dwh;
GO

IF OBJECT_ID('gold.dim_product', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_product
    (
        product_key INT IDENTITY(1,1) PRIMARY KEY,

        product_id VARCHAR(50) NOT NULL,

        category_name_pt VARCHAR(100) NULL,
        category_name_en VARCHAR(100) NULL,

        product_name_length INT NULL,
        product_description_length INT NULL,
        product_photos_qty INT NULL,

        product_weight_g INT NULL,
        product_length_cm INT NULL,
        product_height_cm INT NULL,
        product_width_cm INT NULL
    );
END
GO

---Load data into product
INSERT INTO gold.dim_product
(
    product_id,
    category_name_pt,
    category_name_en,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
)
SELECT
    product_id,
    category_name_pt,
    category_name_en,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM silver.products;

------Check data
SELECT COUNT(*)
FROM silver.products;

SELECT COUNT(*)
FROM gold.dim_product;

----Sellers gold table
USE olist_dwh;
GO

IF OBJECT_ID('gold.dim_seller', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_seller
    (
        seller_key INT IDENTITY(1,1) PRIMARY KEY,

        seller_id VARCHAR(50) NOT NULL,

        zip_code_prefix CHAR(5) NULL,
        city VARCHAR(100) NULL,
        state CHAR(2) NULL
    );
END
GO

--Load data into sellers table
INSERT INTO gold.dim_seller
(
    seller_id,
    zip_code_prefix,
    city,
    state
)
SELECT
    seller_id,
    zip_code_prefix,
    city,
    state
FROM silver.sellers;

SELECT COUNT(*)
FROM silver.sellers;

SELECT COUNT(*)
FROM gold.di;

TRUNCATE TABLE gold.dim_seller;

SELECT COUNT(*)
FROM silver.sellers;

SELECT COUNT(*)
FROM gold.dim_seller;

----Create gold.dim_date
USE olist_dwh;
GO

IF OBJECT_ID('gold.dim_date', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_date
    (
        date_key INT PRIMARY KEY,
        full_date DATE NOT NULL,
        year_no INT NOT NULL,
        quarter_no INT NOT NULL,
        month_no INT NOT NULL,
        month_name VARCHAR(20) NOT NULL,
        day_no INT NOT NULL,
        day_name VARCHAR(20) NOT NULL
    );
END
GO

---Load data
TRUNCATE TABLE gold.dim_date;
 
DECLARE @start_date DATE = '2016-01-01';
DECLARE @end_date DATE = '2018-12-31';
 
WHILE @start_date <= @end_date
BEGIN
 
INSERT INTO gold.dim_date
(
date_key,
full_date,
year_no,
quarter_no,
month_no,
month_name,
day_no,
day_name
)
VALUES
(
CONVERT(INT, FORMAT(@start_date, 'yyyyMMdd')),
@start_date,
YEAR(@start_date),
DATEPART(QUARTER, @start_date),
MONTH(@start_date),
DATENAME(MONTH, @start_date),
DAY(@start_date),
DATENAME(WEEKDAY, @start_date)
);
 
SET @start_date = DATEADD(DAY, 1, @start_date);
 
END
GO
Validate
SQL
SELECT COUNT(*)
FROM gold.dim_date;

---Check data
SELECT COUNT(*)
FROM gold.dim_date;

------------------------------------------------------------------------------------Facts tables---------------------------------------------------------------------------------
----Before building facts table, check the below count data for silver tables

SELECT COUNT(*) AS orders
FROM silver.orders;

SELECT COUNT(*) AS order_items
FROM silver.order_items;

SELECT COUNT(*) AS order_payments
FROM silver.order_payments;

SELECT COUNT(*) AS order_reviews
FROM silver.order_reviews;

---Create gold fact table
USE olist_dwh;
GO

IF OBJECT_ID('gold.fact_sales', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_sales
    (
        sales_key INT IDENTITY(1,1) PRIMARY KEY,

        order_id VARCHAR(50) NOT NULL,
        order_item_id INT NOT NULL,

        customer_key INT NOT NULL,
        product_key INT NOT NULL,
        seller_key INT NOT NULL,

        order_date_key INT NOT NULL,

        price DECIMAL(18,2) NOT NULL,
        freight_value DECIMAL(18,2) NOT NULL,

        review_score TINYINT NULL,
        payment_value DECIMAL(18,2) NULL
    );
END
GO

---Insert into fact table

TRUNCATE TABLE gold.fact_sales;

INSERT INTO gold.fact_sales
(
    order_id,
    order_item_id,
    customer_key,
    product_key,
    seller_key,
    order_date_key,
    price,
    freight_value,
    review_score
)
SELECT
    oi.order_id,
    oi.order_item_id,

    dc.customer_key,

    dp.product_key,

    ds.seller_key,

    CAST(CONVERT(VARCHAR(8), o.purchase_ts, 112) AS INT) AS order_date_key,

    oi.price,

    oi.freight_value,

    r.review_score

FROM silver.order_items oi

INNER JOIN silver.orders o
    ON oi.order_id = o.order_id

INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1

INNER JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id

INNER JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id

LEFT JOIN silver.order_reviews r
    ON oi.order_id = r.order_id;

-----Check data count
SELECT COUNT(*)
FROM gold.fact_sales;

SELECT
    order_id,
    COUNT(*) AS review_count
FROM silver.order_reviews
GROUP BY order_id
HAVING COUNT(*) > 1;

SELECT COUNT(*)
FROM
(
    SELECT DISTINCT order_id
    FROM silver.order_reviews
) r;

SELECT COUNT(*)
FROM silver.order_reviews;

SELECT
    customer_id,
    COUNT(*) AS cnt
FROM gold.dim_customer
GROUP BY customer_id
HAVING COUNT(*) > 1;

SELECT
    product_id,
    COUNT(*) AS cnt
FROM gold.dim_product
GROUP BY product_id
HAVING COUNT(*) > 1;

SELECT
    seller_id,
    COUNT(*) AS cnt
FROM gold.dim_seller
GROUP BY seller_id
HAVING COUNT(*) > 1;

SELECT COUNT(*)
FROM gold.dim_product;


TRUNCATE TABLE gold.dim_product;

INSERT INTO gold.dim_product
(
    product_id,
    category_name_pt,
    category_name_en,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
)
SELECT
    product_id,
    category_name_pt,
    category_name_en,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM silver.products;

SELECT product_id, COUNT(*) AS cnt
FROM gold.dim_product
GROUP BY product_id
HAVING COUNT(*) > 1;

---Reload fact table
TRUNCATE TABLE gold.fact_sales;

INSERT INTO gold.fact_sales
(
    order_id,
    order_item_id,
    customer_key,
    product_key,
    seller_key,
    order_date_key,
    price,
    freight_value,
    review_score
)
SELECT
    oi.order_id,
    oi.order_item_id,

    dc.customer_key,

    dp.product_key,

    ds.seller_key,

    CAST(CONVERT(VARCHAR(8), o.purchase_ts, 112) AS INT) AS order_date_key,

    oi.price,

    oi.freight_value,

    r.review_score

FROM silver.order_items oi

INNER JOIN silver.orders o
    ON oi.order_id = o.order_id

INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1

INNER JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id

INNER JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id

LEFT JOIN silver.order_reviews r
    ON oi.order_id = r.order_id;


SELECT COUNT(*)
FROM silver.order_items;

SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id;

SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1;

   SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
INNER JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id;

    SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
INNER JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id
INNER JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id;


    SELECT COUNT(*)
FROM gold.dim_product;

SELECT COUNT(DISTINCT product_id)
FROM gold.dim_product;

SELECT COUNT(DISTINCT product_id)
FROM gold.dim_product;

SELECT COUNT(*)
FROM silver.order_items;

SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id;

    SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1;

   SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
INNER JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id;


    SELECT COUNT(*)
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
INNER JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
INNER JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id
INNER JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id;



    SELECT COUNT(*)
FROM gold.dim_customer;

SELECT COUNT(*)
FROM gold.dim_customer
WHERE is_current = 1;

SELECT TOP 10
    customer_id
FROM silver.orders;

SELECT TOP 10
    customer_id
FROM gold.dim_customer;

SELECT COUNT(DISTINCT customer_id)
FROM silver.orders;

SELECT COUNT(DISTINCT customer_id)
FROM gold.dim_customer;

SELECT COUNT(*)
FROM silver.orders o
LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
WHERE dc.customer_id IS NULL;

SELECT TOP 20 *
FROM silver.customers
WHERE customer_id LIKE '%"%';

SELECT TOP 20 *
FROM gold.dim_customer
WHERE customer_id LIKE '%"%';

SELECT COUNT(*)
FROM silver.customers
WHERE customer_id LIKE '%"%'


-----Gold again
SELECT COUNT(*) AS silver_order_items
FROM silver.order_items;

SELECT COUNT(*) AS gold_fact_sales
FROM gold.fact_sales;

SELECT COUNT(*) AS missing_customers
FROM silver.orders o
LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
WHERE dc.customer_key IS NULL;

SELECT COUNT(*) AS missing_products
FROM silver.order_items oi
LEFT JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id
WHERE dp.product_key IS NULL;

SELECT COUNT(*) AS missing_sellers
FROM silver.order_items oi
LEFT JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id
WHERE ds.seller_key IS NULL;

SELECT COUNT(*) AS missing_sellers
FROM silver.order_items oi
LEFT JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id
WHERE ds.seller_key IS NULL;

SELECT
    COUNT(*) AS total_customer_records,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) AS current_records
FROM gold.dim_customer;

SELECT TOP 20
    o.customer_id,
    dc.customer_id AS matched_customer_id,
    dc.customer_key,
    dc.is_current
FROM silver.orders o
LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
WHERE dc.customer_key IS NULL;

SELECT
    COUNT(*) AS affected_order_items
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
WHERE dc.customer_key IS NULL;

SELECT
    COUNT(*) AS affected_order_items
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1
WHERE dc.customer_key IS NULL;

SELECT
    COUNT(*) AS total_order_items,

    SUM(CASE
        WHEN EXISTS (
            SELECT 1
            FROM gold.dim_customer dc
            WHERE dc.customer_id = o.customer_id
        )
        THEN 0 ELSE 1
    END) AS customers_not_in_dimension,

    SUM(CASE
        WHEN EXISTS (
            SELECT 1
            FROM gold.dim_customer dc
            WHERE dc.customer_id = o.customer_id
              AND dc.is_current = 1
        )
        THEN 0 ELSE 1
    END) AS customers_without_current_record

FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id;

    USE olist_dwh;
GO

SELECT
    COUNT(*) AS total_order_items,
    SUM(CASE WHEN dc.customer_id IS NULL THEN 1 ELSE 0 END) AS missing_from_dimension,
    SUM(CASE WHEN dc.is_current = 0 OR dc.is_current IS NULL THEN 1 ELSE 0 END) AS without_current_record

FROM silver.order_items oi

INNER JOIN silver.orders o
    ON oi.order_id = o.order_id

LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id;

    SELECT
    TABLE_SCHEMA,
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE
    (TABLE_SCHEMA = 'silver'
     AND TABLE_NAME IN ('customers', 'orders'))
    OR
    (TABLE_SCHEMA = 'gold'
     AND TABLE_NAME = 'dim_customer')
ORDER BY
    TABLE_SCHEMA,
    TABLE_NAME,
    ORDINAL_POSITION;

    SELECT
    (SELECT COUNT(DISTINCT customer_id)
     FROM silver.customers) AS silver_customer_ids,

    (SELECT COUNT(DISTINCT customer_id)
     FROM gold.dim_customer) AS gold_customer_ids;

     USE olist_dwh;
GO

SELECT
    COUNT(*) AS missing_customer_ids_in_gold
FROM silver.customers sc
LEFT JOIN gold.dim_customer dc
    ON sc.customer_id = dc.customer_id
WHERE dc.customer_id IS NULL;

SELECT
    COUNT(*) AS orders_missing_from_silver_customers
FROM silver.orders o
LEFT JOIN silver.customers sc
    ON o.customer_id = sc.customer_id
WHERE sc.customer_id IS NULL;

SELECT TOP 20
    o.customer_id AS order_customer_id,
    sc.customer_id AS silver_customer_id,
    sc.customer_unique_id
FROM silver.orders o
LEFT JOIN silver.customers sc
    ON o.customer_id = sc.customer_id
WHERE sc.customer_id IS NULL;

SELECT
    COUNT(*) AS matches_customer_id,
    SUM(CASE
        WHEN sc_unique.customer_unique_id IS NOT NULL
        THEN 1 ELSE 0
    END) AS matches_customer_unique_id
FROM silver.orders o
LEFT JOIN silver.customers sc_id
    ON o.customer_id = sc_id.customer_id
LEFT JOIN silver.customers sc_unique
    ON o.customer_id = sc_unique.customer_unique_id;

    USE olist_dwh;
GO

SELECT
    COUNT(*) AS total_orders,

    SUM(CASE
        WHEN sc.customer_id IS NOT NULL THEN 1
        ELSE 0
    END) AS matched_orders,

    SUM(CASE
        WHEN sc.customer_id IS NULL THEN 1
        ELSE 0
    END) AS unmatched_orders

FROM silver.orders o

LEFT JOIN silver.customers sc
    ON o.customer_id = sc.customer_id;

    SELECT TOP 30
    o.customer_id AS order_customer_id,
    LEN(o.customer_id) AS order_id_length,
    DATALENGTH(o.customer_id) AS order_id_bytes
FROM silver.orders o
LEFT JOIN silver.customers sc
    ON o.customer_id = sc.customer_id
WHERE sc.customer_id IS NULL
ORDER BY o.customer_id;

SELECT TOP 30
    customer_id,
    LEN(customer_id) AS customer_id_length,
    DATALENGTH(customer_id) AS customer_id_bytes
FROM silver.customers
ORDER BY customer_id;

SELECT TOP 30
    customer_id,
    customer_unique_id
FROM silver.customers
ORDER BY customer_id;

SELECT
    COUNT(DISTINCT o.customer_id) AS unique_order_customers,
    COUNT(DISTINCT sc.customer_id) AS matched_customer_ids
FROM silver.orders o
LEFT JOIN silver.customers sc
    ON o.customer_id = sc.customer_id;

    SELECT TOP 10
    customer_id,
    customer_unique_id
FROM silver.customers
ORDER BY customer_id;

USE olist_dwh;
GO

DECLARE @test_customer_id VARCHAR(50) =
'000161a058600d5901f007fab4c27140';

SELECT
    (SELECT COUNT(*)
     FROM silver.orders
     WHERE customer_id = @test_customer_id)
        AS matches_in_orders,

    (SELECT COUNT(*)
     FROM silver.customers
     WHERE customer_id = @test_customer_id)
        AS matches_in_customers
        and cus

        USE olist_dwh;
GO

SELECT
    customer_id,
    COUNT(*) AS customer_count
FROM silver.customers
WHERE customer_id = '000161a058600d5901f007fab4c27140'
GROUP BY customer_id;

SELECT
    customer_id,
    COUNT(*) AS order_count
FROM silver.orders
WHERE customer_id = '000161a058600d5901f007fab4c27140'
GROUP BY customer_id;

SELECT
    customer_id,
    customer_unique_id
FROM bronze.customers
WHERE customer_id = '000161a058600d5901f007fab4c27140';

SELECT COUNT(*) AS customers_missing_from_silver
FROM bronze.customers b
LEFT JOIN silver.customers s
    ON b.customer_id = s.customer_id
WHERE s.customer_id IS NULL;

SELECT TOP 20
    b.customer_id,
    b.customer_unique_id
FROM bronze.customers b
LEFT JOIN silver.customers s
    ON b.customer_id = s.customer_id
WHERE s.customer_id IS NULL;

USE olist_dwh;
GO

SELECT COUNT(*) AS customers_in_silver_not_in_bronze
FROM silver.customers s
LEFT JOIN bronze.customers b
    ON s.customer_id = b.customer_id
WHERE b.customer_id IS NULL;

SELECT TOP 20
    s.customer_id,
    s.customer_unique_id
FROM silver.customers s
LEFT JOIN bronze.customers b
    ON s.customer_id = b.customer_id
WHERE b.customer_id IS NULL;

USE olist_dwh;
GO

SELECT
    COUNT(*) AS total_bronze_records,

    SUM(CASE
        WHEN s1.customer_id IS NOT NULL
        THEN 1 ELSE 0
    END) AS customer_id_matches,

    SUM(CASE
        WHEN s2.customer_unique_id IS NOT NULL
        THEN 1 ELSE 0
    END) AS swapped_id_matches

FROM bronze.customers b

LEFT JOIN silver.customers s1
    ON b.customer_id = s1.customer_id

LEFT JOIN silver.customers s2
    ON b.customer_id = s2.customer_unique_id;

    SELECT TOP 10
    b.customer_id AS bronze_customer_id,
    b.customer_unique_id AS bronze_unique_id,
    s.customer_id AS silver_customer_id,
    s.customer_unique_id AS silver_unique_id
FROM bronze.customers b
INNER JOIN silver.customers s
    ON b.customer_id = s.customer_unique_id;

---NB: Verifying source tables
    SELECT
    'olist_stg.bronze.customers' AS table_name,
    COUNT(*) AS total_records
FROM olist_stg.bronze.customers

UNION ALL

SELECT
    'olist_dwh.bronze.customers',
    COUNT(*)
FROM olist_dwh.bronze.customers

UNION ALL

SELECT
    'olist_dwh.silver.customers',
    COUNT(*)
FROM olist_dwh.silver.customers;

---Comparing bronze tables
SELECT
    COUNT(*) AS total_records,
    SUM(CASE
        WHEN s.customer_id IS NOT NULL THEN 1
        ELSE 0
    END) AS matching_customer_ids
FROM olist_stg.bronze.customers b
LEFT JOIN olist_dwh.bronze.customers s
    ON LTRIM(RTRIM(b.customer_id)) =
       LTRIM(RTRIM(s.customer_id));

       --Customer data
       SELECT TOP 10
    s.customer_id AS stg_customer_id,
    d.customer_id AS dwh_customer_id,
    s.customer_unique_id AS stg_unique_id,
    d.customer_unique_id AS dwh_unique_id
FROM olist_stg.bronze.customers s
INNER JOIN olist_dwh.bronze.customers d
    ON s.customer_id = d.customer_id
ORDER BY s.customer_id;


SELECT TOP 20
    s.customer_id,
    s.customer_unique_id
FROM olist_stg.bronze.customers s
LEFT JOIN olist_dwh.bronze.customers d
    ON s.customer_id = d.customer_id
WHERE d.customer_id IS NULL
ORDER BY s.customer_id;


SELECT
    'STG' AS source_table,
    customer_id,
    LEN(customer_id) AS id_length,
    customer_unique_id,
    LEN(customer_unique_id) AS unique_id_length
FROM olist_stg.bronze.customers
WHERE customer_id LIKE '%000161a058600d5901f007fab4c27140%'

UNION ALL

SELECT
    'DWH',
    customer_id,
    LEN(customer_id),
    customer_unique_id,
    LEN(customer_unique_id)
FROM olist_dwh.bronze.customers
WHERE customer_id LIKE '%000161a058600d5901f007fab4c27140%';

SELECT
    COUNT(*) AS total_silver_records,
    SUM(CASE
        WHEN b.customer_id IS NOT NULL THEN 1
        ELSE 0
    END) AS matching_customer_ids,
    SUM(CASE
        WHEN b.customer_id IS NULL THEN 1
        ELSE 0
    END) AS unmatched_customer_ids
FROM silver.customers s
LEFT JOIN olist_dwh.bronze.customers b
    ON s.customer_id = b.customer_id;


    USE olist_dwh;
GO

TRUNCATE TABLE gold.dim_customer;

INSERT INTO gold.dim_customer
(
    customer_id,
    customer_unique_id,
    zip_code_prefix,
    city,
    state,
    effective_date,
    expiry_date,
    is_current
)
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state,
    CAST(GETDATE() AS DATE),
    '9999-12-31',
    1
FROM silver.customers;
GO

SELECT
    COUNT(*) AS total_customer_records,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) AS current_records
FROM gold.dim_customer;

USE olist_dwh;
GO

SELECT
    COUNT(*) AS total_order_items,
    COUNT(dc.customer_key) AS matched_customers,
    COUNT(*) - COUNT(dc.customer_key) AS unmatched_customers
FROM silver.order_items oi
INNER JOIN silver.orders o
    ON oi.order_id = o.order_id
LEFT JOIN gold.dim_customer dc
    ON o.customer_id = dc.customer_id
   AND dc.is_current = 1;


   SELECT
    COUNT(*) AS total_order_items,

    SUM(CASE
        WHEN dp.product_key IS NOT NULL THEN 1
        ELSE 0
    END) AS matched_products,

    SUM(CASE
        WHEN ds.seller_key IS NOT NULL THEN 1
        ELSE 0
    END) AS matched_sellers,

    SUM(CASE
        WHEN dp.product_key IS NULL THEN 1
        ELSE 0
    END) AS unmatched_products,

    SUM(CASE
        WHEN ds.seller_key IS NULL THEN 1
        ELSE 0
    END) AS unmatched_sellers

FROM silver.order_items oi

LEFT JOIN gold.dim_product dp
    ON oi.product_id = dp.product_id

LEFT JOIN gold.dim_seller ds
    ON oi.seller_id = ds.seller_id;


    SELECT
    COUNT(*) AS total_order_items,

    COUNT(dd.date_key) AS matched_order_dates,

    COUNT(*) - COUNT(dd.date_key) AS unmatched_order_dates

FROM silver.order_items oi

INNER JOIN silver.orders o
    ON oi.order_id = o.order_id

LEFT JOIN gold.dim_date dd
    ON CAST(o.order_purchase_timestamp AS DATE) = dd.full_date;

    SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME = 'orders'
ORDER BY ORDINAL_POSITION;

SELECT
    COUNT(*) AS total_order_items,

    COUNT(dd.date_key) AS matched_order_dates,

    COUNT(*) - COUNT(dd.date_key) AS unmatched_order_dates

FROM silver.order_items oi

INNER JOIN silver.orders o
    ON oi.order_id = o.order_id

LEFT JOIN gold.dim_date dd
    ON CAST(o.purchase_ts AS DATE) = dd.full_date;

    SELECT
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'gold'
  AND TABLE_NAME = 'fact_sales'
ORDER BY ORDINAL_POSITION;


---Loading fact table
USE olist_dwh;
GO

BEGIN TRY

    PRINT 'Starting Gold Fact Sales Load...';

    -- Clear existing fact records
    TRUNCATE TABLE gold.fact_sales;

    -- Load sales fact data
    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        customer_key,
        product_key,
        seller_key,
        order_date_key,
        price,
        freight_value,
        review_score,
        payment_value
    )
    SELECT
        oi.order_id,
        oi.order_item_id,
        dc.customer_key,
        dp.product_key,
        ds.seller_key,
        dd.date_key,
        oi.price,
        oi.freight_value,
        rv.review_score,
        pay.payment_value

    FROM silver.order_items oi

    INNER JOIN silver.orders o
        ON oi.order_id = o.order_id

    INNER JOIN gold.dim_customer dc
        ON o.customer_id = dc.customer_id
       AND dc.is_current = 1

    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON CAST(o.purchase_ts AS DATE) = dd.full_date

    LEFT JOIN silver.order_reviews rv
        ON oi.order_id = rv.order_id

    OUTER APPLY
    (
        SELECT
            SUM(p.payment_value) AS payment_value
        FROM silver.order_payments p
        WHERE p.order_id = oi.order_id
    ) pay;

    PRINT 'Gold Fact Sales Load Completed Successfully';

    -- Validate loaded fact records
    SELECT
        COUNT(*) AS total_fact_records,
        COUNT(DISTINCT order_id) AS unique_orders,
        COUNT(DISTINCT customer_key) AS unique_customers,
        SUM(price) AS total_sales,
        SUM(freight_value) AS total_freight,
        COUNT(review_score) AS records_with_reviews,
        COUNT(payment_value) AS records_with_payment_values
    FROM gold.fact_sales;

END TRY

BEGIN CATCH

    PRINT 'Gold Fact Sales Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

---The fact table contains 664 more rows than the original order-item count.
SELECT
    COUNT(*) AS total_fact_rows,
    COUNT(DISTINCT CONCAT(order_id, '-', order_item_id))
        AS unique_order_items,
    COUNT(*) - COUNT(DISTINCT CONCAT(order_id, '-', order_item_id))
        AS duplicate_rows
FROM gold.fact_sales;

SELECT
    order_id,
    COUNT(*) AS review_count
FROM silver.order_reviews
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY review_count DESC;

SELECT
    COUNT(*) AS orders_with_multiple_reviews
FROM
(
    SELECT order_id
    FROM silver.order_reviews
    GROUP BY order_id
    HAVING COUNT(*) > 1
) r;

SELECT
    order_id,
    review_id,
    review_score,
    review_creation_date,
    review_answer_timestamp
FROM silver.order_reviews
WHERE order_id = '03c939fd7fd3b38f8485a0f95798f1f6'
ORDER BY review_creation_date DESC;

SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME = 'order_reviews'
ORDER BY ORDINAL_POSITION;

SELECT
    order_id,
    review_id,
    review_score,
    creation_ts,
    answer_ts
FROM silver.order_reviews
WHERE order_id = '03c939fd7fd3b38f8485a0f95798f1f6'
ORDER BY creation_ts DESC;



USE olist_dwh;
GO

BEGIN TRY

    PRINT 'Starting Gold Fact Sales Load...';

    -- Clear existing fact records
    TRUNCATE TABLE gold.fact_sales;

    -- Load sales fact data
    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        customer_key,
        product_key,
        seller_key,
        order_date_key,
        price,
        freight_value,
        review_score,
        payment_value
    )
    SELECT
        oi.order_id,
        oi.order_item_id,
        dc.customer_key,
        dp.product_key,
        ds.seller_key,
        dd.date_key,
        oi.price,
        oi.freight_value,
        rv.review_score,
        pay.payment_value

    FROM silver.order_items oi

    INNER JOIN silver.orders o
        ON oi.order_id = o.order_id

    INNER JOIN gold.dim_customer dc
        ON o.customer_id = dc.customer_id
       AND dc.is_current = 1

    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON CAST(o.purchase_ts AS DATE) = dd.full_date

    -- Select only the latest review per order
    LEFT JOIN
    (
        SELECT
            order_id,
            review_score,
            ROW_NUMBER() OVER
            (
                PARTITION BY order_id
                ORDER BY creation_ts DESC, review_id DESC
            ) AS rn
        FROM silver.order_reviews
    ) rv
        ON oi.order_id = rv.order_id
       AND rv.rn = 1

    -- Aggregate payment values at order level
    OUTER APPLY
    (
        SELECT
            SUM(p.payment_value) AS payment_value
        FROM silver.order_payments p
        WHERE p.order_id = oi.order_id
    ) pay;

    PRINT 'Gold Fact Sales Load Completed Successfully';

    -- Validate fact records
    SELECT
        COUNT(*) AS total_fact_records,

        COUNT(DISTINCT order_id) AS unique_orders,

        COUNT(DISTINCT CONCAT(order_id, '-', order_item_id))
            AS unique_order_items,

        SUM(price) AS total_sales,

        SUM(freight_value) AS total_freight,

        COUNT(review_score) AS records_with_reviews,

        COUNT(payment_value) AS records_with_payment_values

    FROM gold.fact_sales;

    -- Check duplicate order items
    SELECT
        order_id,
        order_item_id,
        COUNT(*) AS duplicate_count
    FROM gold.fact_sales
    GROUP BY
        order_id,
        order_item_id
    HAVING COUNT(*) > 1;

END TRY

BEGIN CATCH

    PRINT 'Gold Fact Sales Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

SELECT
    fs.order_id,
    fs.order_item_id,
    fs.price,
    fs.freight_value,
    fs.payment_value
FROM gold.fact_sales fs
WHERE fs.payment_value IS NULL;

SELECT *
FROM silver.order_payments
WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';

SELECT
    order_id,
    order_status,
    purchase_ts
FROM silver.orders
WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';

SELECT *
FROM olist_stg.bronze.order_payments
WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';

SELECT *
FROM olist_dwh.bronze.order_payments
WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    --------------------------------------------------
    -- 1. Clear existing Fact Sales data
    --------------------------------------------------

    TRUNCATE TABLE gold.fact_sales;


    --------------------------------------------------
    -- 2. Load Fact Sales
    --------------------------------------------------

    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        customer_key,
        product_key,
        seller_key,
        order_date_key,
        price,
        freight_value,
        review_score,
        payment_value
    )

    SELECT
        oi.order_id,
        oi.order_item_id,
        dc.customer_key,
        dp.product_key,
        ds.seller_key,
        dd.date_key,
        oi.price,
        oi.freight_value,
        lr.review_score,
        pay.payment_value

    FROM silver.order_items oi

    INNER JOIN silver.orders o
        ON oi.order_id = o.order_id

    INNER JOIN gold.dim_customer dc
        ON o.customer_id = dc.customer_id
        AND dc.is_current = 1

    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON CAST(o.purchase_ts AS DATE) = dd.full_date


    --------------------------------------------------
    -- 3. Get the latest review per order
    --------------------------------------------------

    LEFT JOIN
    (
        SELECT
            order_id,
            review_score,
            ROW_NUMBER() OVER
            (
                PARTITION BY order_id
                ORDER BY creation_ts DESC, review_id DESC
            ) AS rn

        FROM silver.order_reviews

    ) lr
        ON oi.order_id = lr.order_id
        AND lr.rn = 1


    --------------------------------------------------
    -- 4. Calculate payment total per order
    --------------------------------------------------

    OUTER APPLY
    (
        SELECT
            SUM(p.payment_value) AS payment_value

        FROM silver.order_payments p

        WHERE p.order_id = oi.order_id

    ) pay;


    --------------------------------------------------
    -- 5. Commit transaction
    --------------------------------------------------

    COMMIT TRANSACTION;


    --------------------------------------------------
    -- 6. Fact Sales validation
    --------------------------------------------------

    SELECT
        COUNT(*) AS total_fact_records,

        COUNT(DISTINCT order_id) AS unique_orders,

        COUNT(DISTINCT
            CONCAT(order_id, '-', order_item_id)
        ) AS unique_order_items,

        SUM(price) AS total_sales,

        SUM(freight_value) AS total_freight,

        SUM(CASE
            WHEN review_score IS NOT NULL THEN 1
            ELSE 0
        END) AS records_with_reviews,

        SUM(CASE
            WHEN payment_value IS NOT NULL THEN 1
            ELSE 0
        END) AS records_with_payment_values,

        SUM(CASE
            WHEN payment_value IS NULL THEN 1
            ELSE 0
        END) AS records_with_null_payment

    FROM gold.fact_sales;


    --------------------------------------------------
    -- 7. Check for duplicate order items
    --------------------------------------------------

    SELECT
        order_id,
        order_item_id,
        COUNT(*) AS duplicate_count

    FROM gold.fact_sales

    GROUP BY
        order_id,
        order_item_id

    HAVING COUNT(*) > 1;


    --------------------------------------------------
    -- 8. Check records with NULL payment values
    --------------------------------------------------

    SELECT
        order_id,
        order_item_id,
        price,
        freight_value,
        payment_value

    FROM gold.fact_sales

    WHERE payment_value IS NULL;


END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_MESSAGE() AS error_message,
        ERROR_LINE() AS error_line;

END CATCH;

SELECT
    'Silver Order Items' AS source_table,
    COUNT(*) AS total_records,
    SUM(price) AS total_sales,
    SUM(freight_value) AS total_freight
FROM silver.order_items

UNION ALL

SELECT
    'Gold Fact Sales',
    COUNT(*),
    SUM(price),
    SUM(freight_value)
FROM gold.fact_sales;

---Gold referential
SELECT
    COUNT(*) AS total_fact_records,

    SUM(CASE WHEN dc.customer_key IS NULL THEN 1 ELSE 0 END)
        AS missing_customers,

    SUM(CASE WHEN dp.product_key IS NULL THEN 1 ELSE 0 END)
        AS missing_products,

    SUM(CASE WHEN ds.seller_key IS NULL THEN 1 ELSE 0 END)
        AS missing_sellers,

    SUM(CASE WHEN dd.date_key IS NULL THEN 1 ELSE 0 END)
        AS missing_dates

FROM gold.fact_sales f

LEFT JOIN gold.dim_customer dc
    ON f.customer_key = dc.customer_key

LEFT JOIN gold.dim_product dp
    ON f.product_key = dp.product_key

LEFT JOIN gold.dim_seller ds
    ON f.seller_key = ds.seller_key

LEFT JOIN gold.dim_date dd
    ON f.order_date_key = dd.date_key;

    ---Gold quality checks
    SELECT
    'dim_customer' AS table_name,
    COUNT(*) AS total_records,
    COUNT(DISTINCT customer_id) AS unique_business_keys
FROM gold.dim_customer

UNION ALL

SELECT
    'dim_product',
    COUNT(*),
    COUNT(DISTINCT product_id)
FROM gold.dim_product

UNION ALL

SELECT
    'dim_seller',
    COUNT(*),
    COUNT(DISTINCT seller_id)
FROM gold.dim_seller

UNION ALL

SELECT
    'dim_date',
    COUNT(*),
    COUNT(DISTINCT full_date)
FROM gold.dim_date;

SELECT
    'dim_customer' AS table_name,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END)
        AS null_business_keys
FROM gold.dim_customer

UNION ALL

SELECT
    'dim_product',
    SUM(CASE WHEN product_id IS NULL THEN 1 ELSE 0 END)
FROM gold.dim_product

UNION ALL

SELECT
    'dim_seller',
    SUM(CASE WHEN seller_id IS NULL THEN 1 ELSE 0 END)
FROM gold.dim_seller

UNION ALL

SELECT
    'dim_date',
    SUM(CASE WHEN full_date IS NULL THEN 1 ELSE 0 END)
FROM gold.dim_date;

SELECT
    COUNT(*) AS total_records,

    SUM(CASE
        WHEN is_current = 1 THEN 1
        ELSE 0
    END) AS current_records,

    SUM(CASE
        WHEN is_current = 0 THEN 1
        ELSE 0
    END) AS historical_records,

    SUM(CASE
        WHEN effective_date IS NULL THEN 1
        ELSE 0
    END) AS null_effective_dates,

    SUM(CASE
        WHEN expiry_date IS NULL THEN 1
        ELSE 0
    END) AS null_expiry_dates,

    SUM(CASE
        WHEN effective_date > expiry_date THEN 1
        ELSE 0
    END) AS invalid_date_ranges

FROM gold.dim_customer;

SELECT
    'dim_product' AS table_name,

    SUM(CASE WHEN product_category_name IS NULL
             THEN 1 ELSE 0 END) AS missing_category,

    SUM(CASE WHEN product_weight_g IS NULL
             THEN 1 ELSE 0 END) AS missing_weight,

    SUM(CASE WHEN product_length_cm IS NULL
             THEN 1 ELSE 0 END) AS missing_length,

    SUM(CASE WHEN product_height_cm IS NULL
             THEN 1 ELSE 0 END) AS missing_height,

    SUM(CASE WHEN product_width_cm IS NULL
             THEN 1 ELSE 0 END) AS missing_width

FROM gold.dim_product

UNION ALL

SELECT
    'dim_seller',

    SUM(CASE WHEN seller_city IS NULL
             THEN 1 ELSE 0 END),

    SUM(CASE WHEN seller_state IS NULL
             THEN 1 ELSE 0 END),

    NULL,
    NULL,
    NULL

FROM gold.dim_seller;

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'gold'
  AND TABLE_NAME IN ('dim_product', 'dim_seller')
ORDER BY
    TABLE_NAME,
    ORDINAL_POSITION;


    SELECT
    'dim_product' AS table_name,

    SUM(CASE WHEN category_name_pt IS NULL
             THEN 1 ELSE 0 END) AS missing_category_pt,

    SUM(CASE WHEN category_name_en IS NULL
             THEN 1 ELSE 0 END) AS missing_category_en,

    SUM(CASE WHEN product_weight_g IS NULL
             THEN 1 ELSE 0 END) AS missing_weight,

    SUM(CASE WHEN product_length_cm IS NULL
             THEN 1 ELSE 0 END) AS missing_length,

    SUM(CASE WHEN product_height_cm IS NULL
             THEN 1 ELSE 0 END) AS missing_height,

    SUM(CASE WHEN product_width_cm IS NULL
             THEN 1 ELSE 0 END) AS missing_width

FROM gold.dim_product

UNION ALL

SELECT
    'dim_seller',

    SUM(CASE WHEN zip_code_prefix IS NULL
             THEN 1 ELSE 0 END),

    SUM(CASE WHEN city IS NULL
             THEN 1 ELSE 0 END),

    SUM(CASE WHEN state IS NULL
             THEN 1 ELSE 0 END),

    NULL,
    NULL,
    NULL

FROM gold.dim_seller;


SELECT
    product_id,
    category_name_pt,
    category_name_en,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM gold.dim_product
WHERE product_weight_g IS NULL
   OR product_length_cm IS NULL
   OR product_height_cm IS NULL
   OR product_width_cm IS NULL;

   SELECT
    product_id,
    category_name_pt,
    category_name_en,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM silver.products
WHERE product_id IN (
    '09ff539a621711667c43eba6a3bd8466',
    '5eb564652db742ff8f28759cd8d2652a'
);

SELECT
    COUNT(*) AS total_invalid_measurements
FROM gold.dim_product
WHERE product_weight_g <= 0
   OR product_length_cm <= 0
   OR product_height_cm <= 0
   OR product_width_cm <= 0;

   SELECT
    product_id,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM gold.dim_product
WHERE product_weight_g <= 0
   OR product_length_cm <= 0
   OR product_height_cm <= 0
   OR product_width_cm <= 0;

   SELECT
    product_id,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM silver.products
WHERE product_id IN (
    '36ba42dd187055e1fbe943b2d11430ca',
    '8038040ee2a71048d4bdbbdc985b69ab',
    '81781c0fed9fe1ad6e8c81fca1e1cb08',
    'e673e90efa65a5409ff4196c038bb5af'
);

SELECT
    COUNT(*) AS total_products,

    SUM(CASE
        WHEN category_name_pt IS NULL THEN 1
        ELSE 0
    END) AS null_category_pt,

    SUM(CASE
        WHEN LTRIM(RTRIM(category_name_pt)) = '' THEN 1
        ELSE 0
    END) AS blank_category_pt,

    SUM(CASE
        WHEN category_name_en IS NULL THEN 1
        ELSE 0
    END) AS null_category_en,

    SUM(CASE
        WHEN LTRIM(RTRIM(category_name_en)) = '' THEN 1
        ELSE 0
    END) AS blank_category_en

FROM gold.dim_product;


SELECT
    COUNT(*) AS total_customers,

    SUM(CASE WHEN zip_code_prefix IS NULL
             THEN 1 ELSE 0 END) AS missing_zip_code,

    SUM(CASE WHEN city IS NULL
             THEN 1 ELSE 0 END) AS missing_city,

    SUM(CASE WHEN state IS NULL
             THEN 1 ELSE 0 END) AS missing_state

FROM gold.dim_customer;


SELECT
    TABLE_SCHEMA,
    TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'gold'
  AND TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME IN (
      'order_payments',
      'order_reviews'
  )
ORDER BY
    TABLE_NAME,
    ORDINAL_POSITION;

    SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'gold'
  AND TABLE_NAME = 'dim_customer'
ORDER BY ORDINAL_POSITION;

SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME = 'orders'
ORDER BY ORDINAL_POSITION;

COLUMN_NAME	DATA_TYPE
order_id	varchar
customer_id	varchar
order_status	varchar
purchase_ts	datetime2
approved_ts	datetime2
delivered_carrier_ts	datetime2
delivered_customer_ts	datetime2
estimated_delivery_ts	datetime2
is_delivery_date_missing	bit

SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME = 'orders'
ORDER BY ORDINAL_POSITION;

SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME = 'orders'
ORDER BY ORDINAL_POSITION;

SELECT
    customer_unique_id,
    COUNT(*) AS customer_versions,
    COUNT(DISTINCT customer_id) AS customer_ids,
    COUNT(CASE WHEN is_current = 1 THEN 1 END) AS current_versions
FROM gold.dim_customer
GROUP BY customer_unique_id
HAVING COUNT(*) > 1
    OR COUNT(CASE WHEN is_current = 1 THEN 1 END) <> 1;

    SELECT
    customer_key,
    customer_id,
    customer_unique_id,
    zip_code_prefix,
    city,
    state,
    effective_date,
    expiry_date,
    is_current
FROM gold.dim_customer
WHERE customer_unique_id IN (
    '00172711b30d52eea8b313a7f2cced02',
    '011575986092c30523ecb71ff10cb473'
)
ORDER BY
    customer_unique_id,
    effective_date,
    customer_id;


    SELECT
    customer_unique_id,
    COUNT(*) AS customer_records,
    COUNT(DISTINCT customer_id) AS customer_ids,
    COUNT(DISTINCT CONCAT(
        COALESCE(city, ''),
        '|',
        COALESCE(state, '')
    )) AS location_versions
FROM silver.customers
GROUP BY customer_unique_id
HAVING COUNT(DISTINCT customer_id) > 1
ORDER BY location_versions DESC, customer_records DESC;

SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_NAME = 'customers'
ORDER BY ORDINAL_POSITION;

SELECT
    customer_unique_id,
    COUNT(*) AS customer_records,
    COUNT(DISTINCT customer_id) AS customer_ids,
    COUNT(DISTINCT CONCAT(
        COALESCE(customer_city, ''),
        '|',
        COALESCE(customer_state, '')
    )) AS location_versions
FROM silver.customers
GROUP BY customer_unique_id
HAVING COUNT(DISTINCT customer_id) > 1
ORDER BY location_versions DESC, customer_records DESC;

SELECT
    c.customer_id,
    c.customer_unique_id,
    c.customer_zip_code_prefix,
    c.customer_city,
    c.customer_state,
    o.purchase_ts
FROM silver.customers c
LEFT JOIN silver.orders o
    ON c.customer_id = o.customer_id
WHERE c.customer_unique_id = 'd44ccec15f5f86d14d6a2cfa67da1975'
ORDER BY o.purchase_ts;

SELECT
    fk.name AS foreign_key_name,
    OBJECT_SCHEMA_NAME(fk.parent_object_id) AS referencing_schema,
    OBJECT_NAME(fk.parent_object_id) AS referencing_table,
    COL_NAME(
        fkc.parent_object_id,
        fkc.parent_column_id
    ) AS referencing_column,
    OBJECT_NAME(fk.referenced_object_id) AS referenced_table
FROM sys.foreign_keys fk
INNER JOIN sys.foreign_key_columns fkc
    ON fk.object_id = fkc.constraint_object_id
WHERE fk.referenced_object_id = OBJECT_ID('gold.dim_customer');

SELECT
    COUNT(*) AS total_sales_records,
    COUNT(d.customer_key) AS matched_customer_records,
    COUNT(*) - COUNT(d.customer_key) AS unmatched_customer_records
FROM gold.fact_sales f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key;

    EXEC sp_help 'gold.dim_customer';

    SELECT
    COLUMNPROPERTY(
        OBJECT_ID('gold.dim_customer'),
        'customer_key',
        'IsIdentity'
    ) AS customer_key_is_identity;


    SELECT
    COUNT(*) AS expected_customer_versions,
    COUNT(DISTINCT customer_unique_id) AS unique_customers
FROM (
    SELECT DISTINCT
        c.customer_unique_id,
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state
    FROM silver.customers c
    INNER JOIN silver.orders o
        ON c.customer_id = o.customer_id
) AS customer_versions;


----SCD Type 2
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    /* STEP 1: Build customer location versions */

    IF OBJECT_ID('tempdb..#CustomerVersions') IS NOT NULL
        DROP TABLE #CustomerVersions;

    WITH CustomerLocations AS
    (
        SELECT
            c.customer_unique_id,
            c.customer_zip_code_prefix,
            c.customer_city,
            c.customer_state,
            MIN(CAST(o.purchase_ts AS DATE)) AS effective_date
        FROM silver.customers c
        INNER JOIN silver.orders o
            ON c.customer_id = o.customer_id
        GROUP BY
            c.customer_unique_id,
            c.customer_zip_code_prefix,
            c.customer_city,
            c.customer_state
    ),
    VersionDates AS
    (
        SELECT
            customer_unique_id,
            customer_zip_code_prefix,
            customer_city,
            customer_state,
            effective_date,
            LEAD(effective_date) OVER
            (
                PARTITION BY customer_unique_id
                ORDER BY effective_date,
                         customer_zip_code_prefix,
                         customer_city,
                         customer_state
            ) AS next_effective_date
        FROM CustomerLocations
    )
    SELECT
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        effective_date,
        CASE
            WHEN next_effective_date IS NULL
                THEN CAST('99991231' AS DATE)
            ELSE DATEADD(DAY, -1, next_effective_date)
        END AS expiry_date,
        CASE
            WHEN next_effective_date IS NULL THEN 1
            ELSE 0
        END AS is_current
    INTO #CustomerVersions
    FROM VersionDates;

    /* STEP 2: Prevent invalid same-day location versions */

    IF EXISTS
    (
        SELECT
            customer_unique_id,
            effective_date
        FROM #CustomerVersions
        GROUP BY
            customer_unique_id,
            effective_date
        HAVING COUNT(*) > 1
    )
    BEGIN
        THROW 50001,
        'Multiple customer locations have the same effective date. Review these records before rebuilding.',
        1;
    END;

    /* STEP 3: Remove dependent fact records first */

    DELETE FROM gold.fact_sales;

    /* STEP 4: Rebuild customer dimension */

    DELETE FROM gold.dim_customer;

    DBCC CHECKIDENT ('gold.dim_customer', RESEED, 0);

    INSERT INTO gold.dim_customer
    (
        customer_id,
        customer_unique_id,
        zip_code_prefix,
        city,
        state,
        effective_date,
        expiry_date,
        is_current
    )
    SELECT
        c.customer_id,
        v.customer_unique_id,
        v.customer_zip_code_prefix,
        v.customer_city,
        v.customer_state,
        v.effective_date,
        v.expiry_date,
        v.is_current
    FROM silver.customers c
    INNER JOIN silver.orders o
        ON c.customer_id = o.customer_id
    INNER JOIN #CustomerVersions v
        ON v.customer_unique_id = c.customer_unique_id
       AND ISNULL(v.customer_zip_code_prefix, '') =
           ISNULL(c.customer_zip_code_prefix, '')
       AND ISNULL(v.customer_city, '') =
           ISNULL(c.customer_city, '')
       AND ISNULL(v.customer_state, '') =
           ISNULL(c.customer_state, '')
    GROUP BY
        c.customer_id,
        v.customer_unique_id,
        v.customer_zip_code_prefix,
        v.customer_city,
        v.customer_state,
        v.effective_date,
        v.expiry_date,
        v.is_current;

    /* STEP 5: Reload Fact Sales with correct historical customer keys */

    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        customer_key,
        product_key,
        seller_key,
        order_date_key,
        price,
        freight_value,
        review_score,
        payment_value
    )
    SELECT
        oi.order_id,
        oi.order_item_id,
        dc.customer_key,
        dp.product_key,
        ds.seller_key,
        dd.date_key,
        oi.price,
        oi.freight_value,
        rv.review_score,
        pay.payment_value
    FROM silver.order_items oi
    INNER JOIN silver.orders o
        ON oi.order_id = o.order_id
    INNER JOIN silver.customers c
        ON o.customer_id = c.customer_id
    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = c.customer_unique_id
       AND ISNULL(dc.zip_code_prefix, '') =
           ISNULL(c.customer_zip_code_prefix, '')
       AND ISNULL(dc.city, '') =
           ISNULL(c.customer_city, '')
       AND ISNULL(dc.state, '') =
           ISNULL(c.customer_state, '')
       AND CAST(o.purchase_ts AS DATE)
           BETWEEN dc.effective_date AND dc.expiry_date
    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id
    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id
    INNER JOIN gold.dim_date dd
        ON CAST(o.purchase_ts AS DATE) = dd.full_date

    OUTER APPLY
    (
        SELECT TOP (1)
            r.review_score
        FROM silver.order_reviews r
        WHERE r.order_id = oi.order_id
        ORDER BY
            r.creation_ts DESC,
            r.review_id DESC
    ) rv

    OUTER APPLY
    (
        SELECT
            SUM(p.payment_value) AS payment_value
        FROM silver.order_payments p
        WHERE p.order_id = oi.order_id
    ) pay;

    COMMIT TRANSACTION;

    PRINT 'Customer SCD Type 2 and Fact Sales reload completed successfully.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;


/* STEP 6: Display results */

SELECT
    COUNT(*) AS customer_versions,
    COUNT(DISTINCT customer_unique_id) AS unique_customers,
    SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END)
        AS current_versions
FROM gold.dim_customer;

SELECT
    COUNT(*) AS fact_sales_records,
    COUNT(DISTINCT order_id) AS unique_orders,
    SUM(price) AS total_sales,
    SUM(freight_value) AS total_freight
FROM gold.fact_sales;

----Checking customers with multiple locations and same date
WITH CustomerLocations AS
(
    SELECT
        c.customer_unique_id,
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state,
        MIN(CAST(o.purchase_ts AS DATE)) AS effective_date
    FROM silver.customers c
    INNER JOIN silver.orders o
        ON c.customer_id = o.customer_id
    GROUP BY
        c.customer_unique_id,
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state
)
SELECT
    customer_unique_id,
    effective_date,
    COUNT(*) AS locations_on_same_date
FROM CustomerLocations
GROUP BY
    customer_unique_id,
    effective_date
HAVING COUNT(*) > 1
ORDER BY customer_unique_id, effective_date;

---Inspect the timestamps
SELECT
    c.customer_unique_id,
    c.customer_id,
    c.customer_zip_code_prefix,
    c.customer_city,
    c.customer_state,
    o.order_id,
    o.purchase_ts
FROM silver.customers c
INNER JOIN silver.orders o
    ON c.customer_id = o.customer_id
WHERE c.customer_unique_id IN
(
    '2410195f6521688005612363835a2671',
    '4e5aba2c9b150920c8c7b5b4ee0c197d',
    '508cae50c5c1e72079d266a513bca9ae',
    '50915df398391da01c01bd5cf272f61b',
    '518199e5f36305bffce18e38aa2642aa',
    '67806996190d3af60247f64e1d03877f',
    '7a6b4947e01039432cac229435d058ee',
    '818a54422350b38d3fb1cb3a1553889f',
    '8b433c0e7b7d2a1f1148b4277cc673f8',
    '8e84222ad36cb6ab528b745ae6e18d11',
    'a5bdd83dc32225fadcedd741693cede2',
    'b531620286c6c6fbd1d3e7b58390fec0',
    'd130666a33d3681209c5c752fe56ee10',
    'd55417a83a73d1702b43988e63f0731a'
)
ORDER BY
    c.customer_unique_id,
    o.purchase_ts;

---Check the count
    WITH CustomerDailyLocations AS
(
    SELECT
        c.customer_unique_id,
        CAST(o.purchase_ts AS DATE) AS effective_date,
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state,
        ROW_NUMBER() OVER
        (
            PARTITION BY
                c.customer_unique_id,
                CAST(o.purchase_ts AS DATE)
            ORDER BY
                o.purchase_ts DESC,
                o.order_id DESC
        ) AS rn
    FROM silver.customers c
    INNER JOIN silver.orders o
        ON c.customer_id = o.customer_id
)
SELECT
    COUNT(*) AS expected_customer_versions,
    COUNT(DISTINCT customer_unique_id) AS unique_customers
FROM CustomerDailyLocations
WHERE rn = 1;


----Revised SCD Type 2 Fact table

/* If this revised script runs successfully, it replaces the customer dimension creation/load logic and the Fact Sales load logic, not necessarily the table creation scripts themselves.
Existing script	What to do
dim_customer table creation	Keep it. The revised script loads the table.
dim_customer initial load	Replace with the revised SCD Type 2 logic.
fact_sales table creation	Keep it.
fact_sales initial load	Replace with the revised Fact Sales load.

Your revised execution order should be:
1. Create gold.dim_customer.
2. Create gold.fact_sales.
3. Run the revised SCD Type 2 and Fact Sales load script.
4. Run the validation queries.  */

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    /* STEP 1: Build one customer location per day */

    IF OBJECT_ID('tempdb..#CustomerDailyLocations') IS NOT NULL
        DROP TABLE #CustomerDailyLocations;

    WITH CustomerDailyLocations AS
    (
        SELECT
            c.customer_id,
            c.customer_unique_id,
            c.customer_zip_code_prefix,
            c.customer_city,
            c.customer_state,
            CAST(o.purchase_ts AS DATE) AS effective_date,
            ROW_NUMBER() OVER
            (
                PARTITION BY
                    c.customer_unique_id,
                    CAST(o.purchase_ts AS DATE)
                ORDER BY
                    o.purchase_ts DESC,
                    o.order_id DESC
            ) AS rn
        FROM silver.customers c
        INNER JOIN silver.orders o
            ON c.customer_id = o.customer_id
    )
    SELECT
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        effective_date
    INTO #CustomerDailyLocations
    FROM CustomerDailyLocations
    WHERE rn = 1;

    /* STEP 2: Calculate SCD Type 2 expiry dates */

    IF OBJECT_ID('tempdb..#CustomerVersions') IS NOT NULL
        DROP TABLE #CustomerVersions;

    WITH VersionDates AS
    (
        SELECT
            customer_id,
            customer_unique_id,
            customer_zip_code_prefix,
            customer_city,
            customer_state,
            effective_date,
            LEAD(effective_date) OVER
            (
                PARTITION BY customer_unique_id
                ORDER BY effective_date
            ) AS next_effective_date
        FROM #CustomerDailyLocations
    )
    SELECT
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        effective_date,
        CASE
            WHEN next_effective_date IS NULL
                THEN CAST('99991231' AS DATE)
            ELSE DATEADD(DAY, -1, next_effective_date)
        END AS expiry_date,
        CASE
            WHEN next_effective_date IS NULL THEN 1
            ELSE 0
        END AS is_current
    INTO #CustomerVersions
    FROM VersionDates;

    /* STEP 3: Validate customer versions */

    IF EXISTS
    (
        SELECT customer_unique_id
        FROM #CustomerVersions
        GROUP BY customer_unique_id
        HAVING SUM(is_current) <> 1
    )
    BEGIN
        THROW 50001,
        'Customer SCD Type 2 validation failed: expected exactly one current version per customer.',
        1;
    END;

    /* STEP 4: Remove existing Fact Sales records */

    DELETE FROM gold.fact_sales;

    /* STEP 5: Rebuild Customer Dimension */

    DELETE FROM gold.dim_customer;

    DBCC CHECKIDENT ('gold.dim_customer', RESEED, 0);

    INSERT INTO gold.dim_customer
    (
        customer_id,
        customer_unique_id,
        zip_code_prefix,
        city,
        state,
        effective_date,
        expiry_date,
        is_current
    )
    SELECT
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        effective_date,
        expiry_date,
        is_current
    FROM #CustomerVersions;

    /* STEP 6: Reload Fact Sales */

    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        customer_key,
        product_key,
        seller_key,
        order_date_key,
        price,
        freight_value,
        review_score,
        payment_value
    )
    SELECT
        oi.order_id,
        oi.order_item_id,
        dc.customer_key,
        dp.product_key,
        ds.seller_key,
        dd.date_key,
        oi.price,
        oi.freight_value,
        rv.review_score,
        pay.payment_value
    FROM silver.order_items oi

    INNER JOIN silver.orders o
        ON oi.order_id = o.order_id

    INNER JOIN silver.customers c
        ON o.customer_id = c.customer_id

    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = c.customer_unique_id
       AND CAST(o.purchase_ts AS DATE)
           BETWEEN dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON CAST(o.purchase_ts AS DATE) = dd.full_date

    OUTER APPLY
    (
        SELECT TOP (1)
            r.review_score
        FROM silver.order_reviews r
        WHERE r.order_id = oi.order_id
        ORDER BY
            r.creation_ts DESC,
            r.review_id DESC
    ) rv

    OUTER APPLY
    (
        SELECT
            SUM(p.payment_value) AS payment_value
        FROM silver.order_payments p
        WHERE p.order_id = oi.order_id
    ) pay;

    /* STEP 7: Validate Fact Sales row count */

    IF (SELECT COUNT(*) FROM gold.fact_sales) <> 
       (SELECT COUNT(*) FROM silver.order_items)
    BEGIN
        THROW 50002,
        'Fact Sales row count does not match Silver order items.',
        1;
    END;

    COMMIT TRANSACTION;

    PRINT 'SCD Type 2 and Fact Sales reload completed successfully.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;


/* STEP 8: Display validation results */

SELECT
    COUNT(*) AS customer_versions,
    COUNT(DISTINCT customer_unique_id) AS unique_customers,
    SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END)
        AS current_versions
FROM gold.dim_customer;

SELECT
    COUNT(*) AS fact_sales_records,
    COUNT(DISTINCT order_id) AS unique_orders,
    SUM(price) AS total_sales,
    SUM(freight_value) AS total_freight
FROM gold.fact_sales;

