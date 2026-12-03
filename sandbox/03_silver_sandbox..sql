---Creating silver tables

---Check that silver schema exists
SELECT *
FROM sys.schemas
WHERE name = 'silver';

---1.a. Create customers table

USE olist_dwh;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.tables AS t
    INNER JOIN sys.schemas AS s
        ON t.schema_id = s.schema_id
    WHERE t.name = 'customers'
      AND s.name = 'silver'
)
BEGIN
    CREATE TABLE silver.customers
    (
        customer_id VARCHAR(50) NOT NULL,
        customer_unique_id VARCHAR(50) NOT NULL,
        customer_zip_code_prefix VARCHAR(10) NULL,
        customer_city VARCHAR(100) NULL,
        customer_state VARCHAR(10) NULL
    );
END;
GO

---Drop table for testing and troubleshooting  purposes
DROP TABLE silver.customers;

----1.b. Load customers table
/*TRUNCATE TABLE silver.customers;

INSERT INTO silver.customers
(
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state
)
SELECT DISTINCT
    LTRIM(RTRIM(customer_id)),
    LTRIM(RTRIM(customer_unique_id)),
    CAST(REPLACE(customer_zip_code_prefix, '"', '') AS INT),
    LTRIM(RTRIM(customer_city)),
    UPPER(LTRIM(RTRIM(customer_state)))
FROM olist_stg.bronze.customers
WHERE customer_id IS NOT NULL;
*/

--Using try catch for trouble shooting
USE olist_dwh;
GO

BEGIN TRY

    PRINT 'Starting Silver Customer Load...';

    -- Re-runnable load
    TRUNCATE TABLE silver.customers;

    -- Load cleaned data from Bronze
    INSERT INTO silver.customers
    (
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    )
    SELECT DISTINCT
        LTRIM(RTRIM(customer_id)) AS customer_id,
        LTRIM(RTRIM(customer_unique_id)) AS customer_unique_id,

        -- Preserve leading zeros
        REPLACE(
            LTRIM(RTRIM(customer_zip_code_prefix)),
            '"',
            ''
        ) AS customer_zip_code_prefix,

        LTRIM(RTRIM(customer_city)) AS customer_city,

        UPPER(
            LTRIM(RTRIM(customer_state))
        ) AS customer_state

    FROM olist_stg.bronze.customers

    WHERE customer_id IS NOT NULL
      AND customer_unique_id IS NOT NULL;

    PRINT 'Silver Customer Load Completed Successfully';

    -- Validation
    SELECT
        COUNT(*) AS rows_loaded
    FROM silver.customers;

END TRY

BEGIN CATCH

    PRINT 'Silver Customer Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

---Check the customers table that the zip code field has same leading zeroes in both bronze and silver tables
SELECT count (*)
FROM silver.customers
WHERE customer_zip_code_prefix LIKE '0%';

SELECT count (*)
FROM bronze.customers
WHERE customer_zip_code_prefix LIKE '0%';

SELECT TOP 20 customer_zip_code_prefix
FROM silver.customers
ORDER BY customer_zip_code_prefix;


---Check the count of customers in bronze

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_id) AS distinct_customers
FROM bronze.customers;

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_id) AS distinct_customers
FROM silver.customers;

--Check table definitions
sp_help 'silver.customers';

use olist_dwh
go
select * from silver.customers

SELECT COUNT(*) AS Customers FROM silver.customers;

SELECT TOP 1 *
FROM bronze.customers;

SELECT
    COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'bronze'
AND TABLE_NAME = 'customers'
ORDER BY ORDINAL_POSITION;

sp_help 'silver.customers';

SELECT count (*)
FROM bronze.customers;

SELECT count (*)
FROM silver.customers;

DROP TABLE IF EXISTS silver.customers;
GO

CREATE TABLE silver.customers
(
    customer_id VARCHAR(50) NOT NULL,
    customer_unique_id VARCHAR(50) NOT NULL,
    customer_zip_code_prefix INT NULL,
    customer_city VARCHAR(100) NULL,
    customer_state CHAR(2) NULL
);
GO

--------------------

--2.a.geolocation
--Create geolocation table

sp_help 'silver.customers';
sp_help 'silver.orders';

use olist_dwh
drop table silver.geolocations
drop table silver.order_items
drop table silver.order_payments
drop table silver.order_reviews
drop table silver.orders
drop table silver.products
drop table silver.sellers


select * from silver.geolocations

drop 

select * from silver.order_items
select * from silver.order_payments
select * from silver.order_reviews
select * from silver.orders
select * from silver.products
select * from silver.sellers



USE olist_dwh;

IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'orders'
)
BEGIN
    CREATE TABLE bronze.orders
    (
        order_id VARCHAR(50),
        customer_id VARCHAR(50),
        order_status VARCHAR(50),
        order_purchase_timestamp VARCHAR(50),
        order_approved_at VARCHAR(50),
        order_delivered_carrier_date VARCHAR(50),
        order_delivered_customer_date VARCHAR(50),
        order_estimated_delivery_date VARCHAR(50)
    );
END;

---2b Load data into geolocation

USE olist_dwh;
GO
IF OBJECT_ID('silver.geolocations') IS NULL
CREATE TABLE silver.geolocations (zip_code_prefix CHAR(5) NOT NULL PRIMARY KEY, latitude DECIMAL(18,8) NULL, longitude DECIMAL(18,8) NULL, city VARCHAR(100) NULL, state CHAR(2) NULL);


select * from silver.geolocations

Use olist_dwh
go

TRUNCATE TABLE silver.geolocations;

INSERT INTO silver.geolocations
(
    zip_code_prefix,
    latitude,
    longitude,
    city,
    state
)
SELECT
    RIGHT('00000' + geolocation_zip_code_prefix, 5),
    AVG(TRY_CAST(geolocation_lat AS DECIMAL(18,8))),
    AVG(TRY_CAST(geolocation_lng AS DECIMAL(18,8))),
    MAX(LOWER(LTRIM(RTRIM(geolocation_city)))),
    MAX(UPPER(LTRIM(RTRIM(geolocation_state))))
FROM olist_stg.bronze.geolocation
GROUP BY geolocation_zip_code_prefix;

TRUNCATE TABLE silver.geolocations;

INSERT INTO silver.geolocations
(
    zip_code_prefix,
    latitude,
    longitude,
    city,
    state
)
SELECT
    RIGHT('00000' + CAST(geolocation_zip_code_prefix AS VARCHAR(5)), 5),
    AVG(TRY_CAST(geolocation_lat AS DECIMAL(18,8))),
    AVG(TRY_CAST(geolocation_lng AS DECIMAL(18,8))),
    MAX(LOWER(LTRIM(RTRIM(geolocation_city)))),
    MAX(UPPER(LTRIM(RTRIM(geolocation_state))))
FROM olist_stg.bronze.geolocation
GROUP BY geolocation_zip_code_prefix;

ALTER TABLE silver.geolocations
ALTER COLUMN state CHAR(2);

ALTER TABLE silver.geolocations
ALTER COLUMN city VARCHAR(100);

sp_help 'silver.geolocations';

-- Products
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'products'
)
BEGIN
    CREATE TABLE bronze.products
    (
        product_id VARCHAR(50),
    product_category_name VARCHAR(100),
    product_name_lenght VARCHAR(50),
    product_description_lenght VARCHAR(50),
    product_photos_qty VARCHAR(50),
    product_weight_g VARCHAR(50),
    product_length_cm VARCHAR(50),
    product_height_cm VARCHAR(50),
    product_width_cm VARCHAR(50)
    );
END;

-- Order Items
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'order_items'
)
BEGIN
    CREATE TABLE bronze.order_items
    (
        order_id VARCHAR(50),
        order_item_id INT,
        product_id VARCHAR(50),
        seller_id VARCHAR(50),
        shipping_limit_date DATETIME,
        price DECIMAL(18,2),
        freight_value DECIMAL(18,2)
    );
END;

-- Payments
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'order_payments'
)
BEGIN
    CREATE TABLE bronze.payments
    (
        order_id VARCHAR(50),
        payment_sequential INT,
        payment_type VARCHAR(50),
        payment_installments INT,
        payment_value DECIMAL(18,2)
    );
END;

-- Reviews
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'order_reviews'
)
BEGIN
    CREATE TABLE bronze.reviews
    (
        review_id VARCHAR(50),
        order_id VARCHAR(50),
        review_score INT,
        review_comment_title VARCHAR(255),
        review_comment_message VARCHAR(MAX),
        review_creation_date DATETIME,
        review_answer_timestamp DATETIME
    );
END;


-- Sellers
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'sellers'
)
BEGIN
    CREATE TABLE bronze.sellers
    (
        seller_id VARCHAR(50),
        seller_zip_code_prefix VARCHAR(20),
        seller_city VARCHAR(100),
        seller_state VARCHAR(10)
    );
END;

-- Geolocation
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'geolocation'
)
BEGIN
    CREATE TABLE bronze.geolocation
    (
        geolocation_zip_code_prefix VARCHAR(20),
        geolocation_lat DECIMAL(18,8),
        geolocation_lng DECIMAL(18,8),
        geolocation_city VARCHAR(100),
        geolocation_state VARCHAR(10)
    );
END;

---Product category translation

IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'product_category_translation'
)
BEGIN
    CREATE TABLE bronze.product_category_name_translation
    (

	product_category_name NVARCHAR(255),
    	product_category_name_english NVARCHAR(255)
    );
END

-- Verify tables
SELECT name
FROM sys.tables
WHERE name LIKE 'stg_%'
ORDER BY name;

---Count the data loaded in all the tables

SELECT COUNT(*) AS Customers FROM dbo.stg_customers;
SELECT COUNT(*) AS Geolocation FROM dbo.stg_geolocation;
SELECT COUNT(*) AS OrderItems FROM dbo.stg_order_items;
SELECT COUNT(*) AS Payments FROM dbo.stg_payments;
SELECT COUNT(*) AS Products FROM dbo.stg_products;
SELECT COUNT(*) AS Reviews FROM dbo.stg_reviews;
SELECT COUNT(*) AS Sellers FROM dbo.stg_sellers;
SELECT COUNT(*) AS Orders FROM dbo.stg_orders;
SELECT COUNT(*) AS ProductCategoryTranslation FROM dbo.stg_product_category_translation;


---lOAD SILVER DATA
BEGIN TRY

    PRINT 'Starting Silver Product Load';

    -- Re-runnable load
    TRUNCATE TABLE silver.products;

    -- Load cleaned data from Bronze
    INSERT INTO silver.products
    (
        product_id,
        product_category_name,
        product_name_length,
        product_description_length,
        product_photos_qty,
        product_weight_g,
        product_length_cm,
        product_height_cm,
        product_width_cm
    )
    SELECT DISTINCT
        LTRIM(RTRIM(product_id)) AS product_id,

        LOWER(
            LTRIM(RTRIM(product_category_name))
        ) AS product_category_name,

        TRY_CAST(product_name_length AS INT) AS product_name_length,
        TRY_CAST(product_description_length AS INT) AS product_description_length,
        TRY_CAST(product_photos_qty AS INT) AS product_photos_qty,
        TRY_CAST(product_weight_g AS INT) AS product_weight_g,
        TRY_CAST(product_length_cm AS INT) AS product_length_cm,
        TRY_CAST(product_height_cm AS INT) AS product_height_cm,
        TRY_CAST(product_width_cm AS INT) AS product_width_cm

    FROM olist_stg.bronze.products

    WHERE product_id IS NOT NULL;

    PRINT 'Silver Product Load Completed Successfully';

    -- Validation
    SELECT
        COUNT(*) AS rows_loaded
    FROM silver.products;

END TRY

BEGIN CATCH

    PRINT 'Silver Product Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

SELECT TOP 1 *
FROM bronze.products;

INSERT INTO silver.products
(
    product_id,
    product_category_name,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
)
SELECT DISTINCT
    LTRIM(RTRIM(product_id)),
    LOWER(LTRIM(RTRIM(product_category_name))),
    TRY_CAST(product_name_lenght AS INT),
    TRY_CAST(product_description_lenght AS INT),
    TRY_CAST(product_photos_qty AS INT),
    TRY_CAST(product_weight_g AS INT),
    TRY_CAST(product_length_cm AS INT),
    TRY_CAST(product_height_cm AS INT),
    TRY_CAST(product_width_cm AS INT)
FROM olist_stg.bronze.products
WHERE product_id IS NOT NULL;

sp_help 'silver.products';

USE olist_dwh;
GO

IF OBJECT_ID('silver.geolocation', 'U') IS NULL
BEGIN
    CREATE TABLE silver.geolocation
    (
        zip_code_prefix CHAR(5) NOT NULL,
        latitude DECIMAL(18,8) NULL,
        longitude DECIMAL(18,8) NULL,
        city VARCHAR(100) NULL,
        state CHAR(2) NULL
    );
END
GO

USE olist_dwh;
GO

BEGIN TRY

    PRINT 'Starting Silver Geolocation Load';

    -- Re-runnable
    TRUNCATE TABLE silver.geolocation;

    -- Load cleaned and deduplicated data
    INSERT INTO silver.geolocation
    (
        zip_code_prefix,
        latitude,
        longitude,
        city,
        state
    )
    SELECT DISTINCT
        RIGHT('00000' + LTRIM(RTRIM(geolocation_zip_code_prefix)), 5) AS zip_code_prefix,

        TRY_CAST(geolocation_lat AS DECIMAL(18,8)) AS latitude,

        TRY_CAST(geolocation_lng AS DECIMAL(18,8)) AS longitude,

        LTRIM(RTRIM(geolocation_city)) AS city,

        UPPER(
            LTRIM(RTRIM(geolocation_state))
        ) AS state

    FROM bronze.geolocation

    WHERE geolocation_zip_code_prefix IS NOT NULL;

    PRINT 'Silver Geolocation Load Completed Successfully';

    -- Validation
    SELECT COUNT(*) AS rows_loaded
    FROM silver.geolocation;

END TRY

BEGIN CATCH

    PRINT 'Silver Geolocation Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

---verifying the difference in the number of records from both bronze and silver
select count (*) from bronze.geolocation
select count (*) from bronze.geolocation

SELECT COUNT(*) AS bronze_count
FROM bronze.geolocation;

SELECT COUNT(*) AS silver_count
FROM silver.geolocation;

SELECT COUNT(*) AS bronze_count
FROM bronze.customers;

SELECT COUNT(*) AS silver_count
FROM silver.customers;

-----sellers table
USE olist_dwh;
GO

IF OBJECT_ID('silver.sellers', 'U') IS NULL
BEGIN
    CREATE TABLE silver.sellers
    (
        seller_id VARCHAR(50) NOT NULL PRIMARY KEY,
        zip_code_prefix CHAR(5) NULL,
        city VARCHAR(100) NULL,
        state CHAR(2) NULL
    );
END
GO

USE olist_dwh

BEGIN TRY

    PRINT 'Starting Silver Sellers Load';

    -- Re-runnable
    TRUNCATE TABLE silver.sellers;

    -- Load cleaned and deduplicated data
    INSERT INTO silver.sellers
    (
        seller_id,
        zip_code_prefix,
        city,
        state
    )
    SELECT DISTINCT
        LTRIM(RTRIM(seller_id)) AS seller_id,

        RIGHT(
            '00000' + LTRIM(RTRIM(seller_zip_code_prefix)),
            5
        ) AS zip_code_prefix,

        LTRIM(RTRIM(seller_city)) AS city,

        UPPER(
            LTRIM(RTRIM(seller_state))
        ) AS state

    FROM bronze.sellers

    WHERE seller_id IS NOT NULL;

    PRINT 'Silver Sellers Load Completed Successfully';

    -- Validation
    SELECT COUNT(*) AS rows_loaded
    FROM silver.sellers;

END TRY

BEGIN CATCH

    PRINT 'Silver Sellers Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

SELECT COUNT(*) AS bronze_count
FROM bronze.sellers;

SELECT COUNT(*) AS silver_count
FROM silver.sellers;

---product translation table creation
USE olist_dwh;
GO

IF OBJECT_ID('silver.product_category_translation', 'U') IS NULL
BEGIN
    CREATE TABLE silver.product_category_translation
    (
        category_name_pt VARCHAR(100) NOT NULL PRIMARY KEY,
        category_name_en VARCHAR(100) NOT NULL
    );
END
GO

----Load into the product transalation table
USE olist_dwh
BEGIN TRY

    PRINT 'Starting Silver Product Category Translation Load';

    TRUNCATE TABLE silver.product_category_translation;

    INSERT INTO silver.product_category_translation
    (
        category_name_pt,
        category_name_en
    )
    SELECT DISTINCT
        LOWER(LTRIM(RTRIM(product_category_name))),
        LOWER(LTRIM(RTRIM(product_category_name_english)))
    FROM bronze.product_category_translation
    WHERE product_category_name IS NOT NULL;

    PRINT 'Silver Product Category Translation Load Completed Successfully';

    SELECT COUNT(*) AS rows_loaded
    FROM silver.product_category_translation;

END TRY

BEGIN CATCH

    PRINT 'Silver Product Category Translation Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

----Products table creation

USE olist_dwh;
GO

IF OBJECT_ID('silver.products', 'U') IS NULL
BEGIN
    CREATE TABLE silver.products
    (
        product_id VARCHAR(50) NOT NULL PRIMARY KEY,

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

---Load into the products table
USE olist_dwh
BEGIN TRY

    PRINT 'Starting Silver Products Load';

    TRUNCATE TABLE silver.products;

    INSERT INTO silver.products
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
    SELECT DISTINCT
        LTRIM(RTRIM(p.product_id)) AS product_id,

        LOWER(LTRIM(RTRIM(p.product_category_name))) AS category_name_pt,

        t.category_name_en,

        TRY_CAST(p.product_name_lenght AS INT) AS product_name_length,

        TRY_CAST(p.product_description_lenght AS INT) AS product_description_length,

        TRY_CAST(p.product_photos_qty AS INT) AS product_photos_qty,

        TRY_CAST(p.product_weight_g AS INT) AS product_weight_g,

        TRY_CAST(p.product_length_cm AS INT) AS product_length_cm,

        TRY_CAST(p.product_height_cm AS INT) AS product_height_cm,

        TRY_CAST(p.product_width_cm AS INT) AS product_width_cm

    FROM bronze.products p
    LEFT JOIN silver.product_category_translation t
        ON p.product_category_name = t.category_name_pt

    WHERE p.product_id IS NOT NULL;

    PRINT 'Silver Products Load Completed Successfully';

    SELECT COUNT(*) AS rows_loaded
    FROM silver.products;

END TRY

BEGIN CATCH

    PRINT 'Silver Products Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;
GO

SELECT COUNT(*) AS bronze_count
FROM bronze.product_category_translation;

SELECT COUNT(*) AS silver_count
FROM silver.product_category_translation;

----orders table
USE olist_dwh;
GO

IF OBJECT_ID('silver.orders', 'U') IS NULL
BEGIN
    CREATE TABLE silver.orders
    (
        order_id VARCHAR(50) NOT NULL PRIMARY KEY,
        customer_id VARCHAR(50) NOT NULL,
        order_status VARCHAR(20) NOT NULL,
        purchase_ts DATETIME2(0) NULL,
        approved_ts DATETIME2(0) NULL,
        delivered_carrier_ts DATETIME2(0) NULL,
        delivered_customer_ts DATETIME2(0) NULL,
        estimated_delivery_ts DATETIME2(0) NULL,
        is_delivery_date_missing BIT NOT NULL
    );
END
GO

-----load orders table
BEGIN TRY

    PRINT 'Starting Silver Orders Load';

    TRUNCATE TABLE silver.orders;

    INSERT INTO silver.orders
    (
        order_id,
        customer_id,
        order_status,
        purchase_ts,
        approved_ts,
        delivered_carrier_ts,
        delivered_customer_ts,
        estimated_delivery_ts,
        is_delivery_date_missing
    )
    SELECT DISTINCT
        LTRIM(RTRIM(order_id)) AS order_id,

        LTRIM(RTRIM(customer_id)) AS customer_id,

        LOWER(LTRIM(RTRIM(order_status))) AS order_status,

        TRY_CAST(order_purchase_timestamp AS DATETIME2(0)) AS purchase_ts,

        TRY_CAST(order_approved_at AS DATETIME2(0)) AS approved_ts,

        TRY_CAST(order_delivered_carrier_date AS DATETIME2(0)) AS delivered_carrier_ts,

        TRY_CAST(order_delivered_customer_date AS DATETIME2(0)) AS delivered_customer_ts,

        TRY_CAST(order_estimated_delivery_date AS DATETIME2(0)) AS estimated_delivery_ts,

        CASE
            WHEN order_delivered_customer_date IS NULL THEN 1
            ELSE 0
        END AS is_delivery_date_missing

    FROM bronze.orders

    WHERE order_id IS NOT NULL
      AND customer_id IS NOT NULL;

    PRINT 'Silver Orders Load Completed Successfully';

    SELECT COUNT(*) AS rows_loaded
    FROM silver.orders;

END TRY

BEGIN CATCH

    PRINT 'Silver Orders Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

---confirm data
SELECT COUNT(*) AS bronze_count
FROM bronze.orders;

SELECT COUNT(*) AS silver_count
FROM silver.orders;

---Order items table creation
USE olist_dwh;
GO

IF OBJECT_ID('silver.order_items', 'U') IS NULL
BEGIN
    CREATE TABLE silver.order_items
    (
        order_id VARCHAR(50) NOT NULL,
        order_item_id INT NOT NULL,
        product_id VARCHAR(50) NOT NULL,
        seller_id VARCHAR(50) NOT NULL,
        shipping_limit_ts DATETIME2(0) NULL,
        price DECIMAL(18,2) NOT NULL,
        freight_value DECIMAL(18,2) NOT NULL,

        PRIMARY KEY (order_id, order_item_id)
    );
END
GO

---Order items data load
USE olist_dwh;

BEGIN TRY

    PRINT 'Starting Silver Order Items Load';

    TRUNCATE TABLE silver.order_items;

    INSERT INTO silver.order_items
    (
        order_id,
        order_item_id,
        product_id,
        seller_id,
        shipping_limit_ts,
        price,
        freight_value
    )
    SELECT DISTINCT
        LTRIM(RTRIM(order_id)) AS order_id,

        TRY_CAST(order_item_id AS INT) AS order_item_id,

        LTRIM(RTRIM(product_id)) AS product_id,

        LTRIM(RTRIM(seller_id)) AS seller_id,

        TRY_CAST(shipping_limit_date AS DATETIME2(0)) AS shipping_limit_ts,

        TRY_CAST(price AS DECIMAL(18,2)) AS price,

        TRY_CAST(freight_value AS DECIMAL(18,2)) AS freight_value

    FROM bronze.order_items

    WHERE order_id IS NOT NULL
      AND product_id IS NOT NULL
      AND seller_id IS NOT NULL;

    PRINT 'Silver Order Items Load Completed Successfully';

    -- Validation
    SELECT COUNT(*) AS rows_loaded
    FROM silver.order_items;

END TRY

BEGIN CATCH

    PRINT 'Silver Order Items Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;
GO

---Data confirmation
SELECT COUNT(*) AS bronze_count
FROM bronze.order_items;

SELECT COUNT(*) AS silver_count
FROM silver.order_items;

-----Order payment table creation
USE olist_dwh;
GO

IF OBJECT_ID('silver.order_payments', 'U') IS NULL
BEGIN
    CREATE TABLE silver.order_payments
    (
        order_id VARCHAR(50) NOT NULL,
        payment_sequential INT NOT NULL,
        payment_type VARCHAR(30) NOT NULL,
        payment_installments INT NOT NULL,
        payment_value DECIMAL(18,2) NOT NULL,

        PRIMARY KEY (order_id, payment_sequential)
    );
END
GO

-----Load order payment data
BEGIN TRY

    PRINT 'Starting Silver Order Payments Load';

    -- Re-runnable
    TRUNCATE TABLE silver.order_payments;

    INSERT INTO silver.order_payments
    (
        order_id,
        payment_sequential,
        payment_type,
        payment_installments,
        payment_value
    )
    SELECT DISTINCT
        LTRIM(RTRIM(order_id)) AS order_id,

        TRY_CAST(payment_sequential AS INT) AS payment_sequential,

        LOWER(
            LTRIM(RTRIM(payment_type))
        ) AS payment_type,

        TRY_CAST(payment_installments AS INT) AS payment_installments,

        TRY_CAST(payment_value AS DECIMAL(18,2)) AS payment_value

    FROM bronze.order_payments

    WHERE order_id IS NOT NULL;

    PRINT 'Silver Order Payments Load Completed Successfully';

    -- Validation
    SELECT COUNT(*) AS rows_loaded
    FROM silver.order_payments;

END TRY

BEGIN CATCH

    PRINT 'Silver Order Payments Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO


---Check data
SELECT COUNT(*) AS bronze_count
FROM bronze.order_payments;

SELECT COUNT(*) AS silver_count
FROM silver.order_payments;


----Order reviews
USE olist_dwh;
GO

IF OBJECT_ID('silver.order_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE silver.order_reviews
    (
        review_id VARCHAR(50) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        review_score TINYINT NOT NULL,
        comment_title NVARCHAR(500) NULL,
        comment_message NVARCHAR(MAX) NULL,
        creation_ts DATETIME2(0) NULL,
        answer_ts DATETIME2(0) NULL,

        PRIMARY KEY (review_id, order_id)
    );
END
GO

---Load order reviews
BEGIN TRY

    PRINT 'Starting Silver Order Reviews Load';

    -- Re-runnable
    TRUNCATE TABLE silver.order_reviews;

    INSERT INTO silver.order_reviews
    (
        review_id,
        order_id,
        review_score,
        comment_title,
        comment_message,
        creation_ts,
        answer_ts
    )
    SELECT DISTINCT
        LTRIM(RTRIM(review_id)) AS review_id,

        LTRIM(RTRIM(order_id)) AS order_id,

        TRY_CAST(review_score AS TINYINT) AS review_score,

        NULLIF(
            LTRIM(RTRIM(review_comment_title)),
            ''
        ) AS comment_title,

        NULLIF(
            LTRIM(RTRIM(review_comment_message)),
            ''
        ) AS comment_message,

        TRY_CAST(review_creation_date AS DATETIME2(0)) AS creation_ts,

        TRY_CAST(review_answer_timestamp AS DATETIME2(0)) AS answer_ts

    FROM bronze.order_reviews

    WHERE review_id IS NOT NULL
      AND order_id IS NOT NULL;

    PRINT 'Silver Order Reviews Load Completed Successfully';

    -- Validation
    SELECT COUNT(*) AS rows_loaded
    FROM silver.order_reviews;

END TRY

BEGIN CATCH

    PRINT 'Silver Order Reviews Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_SEVERITY() AS error_severity,
        ERROR_STATE() AS error_state,
        ERROR_LINE() AS error_line,
        ERROR_PROCEDURE() AS error_procedure,
        ERROR_MESSAGE() AS error_message;

END CATCH;
GO

---Check data count for order reviews
SELECT COUNT(*) AS bronze_count
FROM bronze.order_reviews;

SELECT COUNT(*) AS silver_count
FROM silver.order_reviews;
