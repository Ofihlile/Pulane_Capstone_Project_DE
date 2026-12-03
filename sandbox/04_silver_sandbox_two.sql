------------------------Create customers table-------------------------------------------------------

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


---Load data into customers table

--Using try catch for trouble shooting
/*USE olist_dwh;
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
*/

---I've change to this one due to issue in the fact table
USE olist_dwh;
GO

BEGIN TRY

    PRINT 'Starting Silver Customer Load...';

    -- Clear existing Silver data for a fresh reload
    TRUNCATE TABLE silver.customers;

    -- Load cleaned customer data from STG Bronze
    INSERT INTO silver.customers
    (
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    )
    SELECT DISTINCT

        -- Clean customer ID
        REPLACE(
            LTRIM(RTRIM(customer_id)),
            '"',
            ''
        ) AS customer_id,

        -- Clean customer unique ID
        REPLACE(
            LTRIM(RTRIM(customer_unique_id)),
            '"',
            ''
        ) AS customer_unique_id,

        -- Clean ZIP code and preserve leading zeros
        REPLACE(
            LTRIM(RTRIM(customer_zip_code_prefix)),
            '"',
            ''
        ) AS customer_zip_code_prefix,

        -- Clean city
        REPLACE(
            LTRIM(RTRIM(customer_city)),
            '"',
            ''
        ) AS customer_city,

        -- Clean and standardise state
        UPPER(
            REPLACE(
                LTRIM(RTRIM(customer_state)),
                '"',
                ''
            )
        ) AS customer_state

    FROM olist_stg.bronze.customers

    WHERE customer_id IS NOT NULL
      AND customer_unique_id IS NOT NULL;

    PRINT 'Silver Customer Load Completed Successfully';

    -- Validate loaded records
    SELECT
        COUNT(*) AS silver_customer_count,
        COUNT(DISTINCT customer_id) AS unique_customer_ids,
        COUNT(DISTINCT customer_unique_id) AS unique_customer_unique_ids
    FROM silver.customers;

    -- Check for remaining quotation marks
    SELECT
        COUNT(*) AS records_with_quotes
    FROM silver.customers
    WHERE customer_id LIKE '%"%'
       OR customer_unique_id LIKE '%"%'
       OR customer_zip_code_prefix LIKE '%"%';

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
------Verify the load----
SELECT COUNT(*) AS bronze_count
FROM bronze.customers;

SELECT COUNT(*) AS silver_count
FROM silver.customers;


------------------------------------Create geolocation table------------------------------------------------------------------------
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

-----------------Load data into geolocation table-------------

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

-----Verify the load
SELECT COUNT(*) AS bronze_count
FROM bronze.geolocation;

SELECT COUNT(*) AS silver_count
FROM silver.geolocation;

-------------------------------------------------------------------Create sellers table-----------------------------------------------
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

-------Load data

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

----Verify the load
SELECT COUNT(*) AS bronze_count
FROM bronze.sellers;

SELECT COUNT(*) AS silver_count
FROM silver.sellers;

-------------------------------------------------------------------------------product translation table creation------------------------------------------------------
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


-------------Load data-------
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

---------------------------------------------------------------------------------------Create products-------------------------------------------------------------------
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

----Load data into Products table------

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
        LTRIM(RTRIM(p.product_id)),

        LOWER(LTRIM(RTRIM(p.product_category_name))),

        t.category_name_en,

        TRY_CAST(p.product_name_lenght AS INT),

        TRY_CAST(p.product_description_lenght AS INT),

        TRY_CAST(p.product_photos_qty AS INT),

        TRY_CAST(p.product_weight_g AS INT),

        TRY_CAST(p.product_length_cm AS INT),

        TRY_CAST(p.product_height_cm AS INT),

        TRY_CAST(p.product_width_cm AS INT)

    FROM bronze.products p
    LEFT JOIN silver.product_category_translation t
        ON LOWER(LTRIM(RTRIM(p.product_category_name)))
         = t.category_name_pt

    WHERE p.product_id IS NOT NULL;

    PRINT 'Silver Products Load Completed Successfully';

    SELECT COUNT(*) AS rows_loaded
    FROM silver.products;

END TRY

BEGIN CATCH

    PRINT 'Silver Products Load Failed';

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_MESSAGE() AS error_message;

END CATCH;

GO

----Check the data between bronze and silver
SELECT COUNT(*) AS bronze_count
FROM bronze.product_category_translation;

SELECT COUNT(*) AS silver_count
FROM silver.product_category_translation;

-----------------------------------------------------------------------------------Create orders table---------------------------------------------------------------------------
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
------------------Load data into orders table
USE olist_dwh;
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

----Orders data count check
SELECT COUNT(*) AS bronze_count
FROM bronze.orders;

SELECT COUNT(*) AS silver_count
FROM silver.orders;
--------------------------------------------------------------------------------------Create orders items table----------------------------------------------------------------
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

-----Order items data load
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

----Check order items data count

---Data confirmation
SELECT COUNT(*) AS bronze_count
FROM bronze.order_items;

SELECT COUNT(*) AS silver_count
FROM silver.order_items;

----------------------------------------------------------------------------------Create order payments table-----------------------------------------------------------------------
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

------Load order payment
USE olist_dwh;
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

----Check data count for order payment
---Data confirmation
SELECT COUNT(*) AS bronze_count
FROM bronze.order_payments;

SELECT COUNT(*) AS silver_count
FROM silver.order_payments;

--------------------------------------------------------------------------------------------------Create order reviews table-------------------------------------------------------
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

-------------Load data
USE olist_dwh;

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

---Verify the count
SELECT COUNT(*) AS bronze_count
FROM bronze.order_reviews;

SELECT COUNT(*) AS silver_count
FROM silver.order_reviews;