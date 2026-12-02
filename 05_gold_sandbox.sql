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
