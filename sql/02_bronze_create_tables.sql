
USE OList_Stg;
GO

/*==============================================================
  1. CREATE BRONZE SCHEMA
==============================================================*/

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'bronze'
)
BEGIN
    EXEC('CREATE SCHEMA bronze');
END;
GO

/*==============================================================
  2. CUSTOMERS
==============================================================*/

IF OBJECT_ID('bronze.customers', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.customers
    (
        customer_id                    VARCHAR(50),
        customer_unique_id             VARCHAR(50),
        customer_zip_code_prefix       VARCHAR(20),
        customer_city                  NVARCHAR(100),
        customer_state                 VARCHAR(10)
    );
END;
GO

/*==============================================================
  3. ORDERS
==============================================================*/

IF OBJECT_ID('bronze.orders', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.orders
    (
        order_id                         VARCHAR(50),
        customer_id                      VARCHAR(50),
        order_status                     VARCHAR(50),
        order_purchase_timestamp         VARCHAR(50),
        order_approved_at                VARCHAR(50),
        order_delivered_carrier_date     VARCHAR(50),
        order_delivered_customer_date    VARCHAR(50),
        order_estimated_delivery_date    VARCHAR(50)
    );
END;
GO

/*==============================================================
  4. PRODUCTS
==============================================================*/

IF OBJECT_ID('bronze.products', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.products
    (
        product_id                   VARCHAR(50),
        product_category_name        NVARCHAR(100),
        product_name_lenght          VARCHAR(50),
        product_description_lenght   VARCHAR(50),
        product_photos_qty           VARCHAR(50),
        product_weight_g             VARCHAR(50),
        product_length_cm            VARCHAR(50),
        product_height_cm            VARCHAR(50),
        product_width_cm             VARCHAR(50)
    );
END;
GO

/*==============================================================
  5. ORDER ITEMS
==============================================================*/

IF OBJECT_ID('bronze.order_items', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.order_items
    (
        order_id              VARCHAR(50),
        order_item_id         VARCHAR(50),
        product_id            VARCHAR(50),
        seller_id             VARCHAR(50),
        shipping_limit_date   VARCHAR(50),
        price                 VARCHAR(50),
        freight_value         VARCHAR(50)
    );
END;
GO

/*==============================================================
  6. ORDER PAYMENTS
==============================================================*/

IF OBJECT_ID('bronze.order_payments', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.order_payments
    (
        order_id               VARCHAR(50),
        payment_sequential     VARCHAR(50),
        payment_type           VARCHAR(50),
        payment_installments   VARCHAR(50),
        payment_value          VARCHAR(50)
    );
END;
GO

/*==============================================================
  7. ORDER REVIEWS
==============================================================*/

IF OBJECT_ID('bronze.order_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.order_reviews
    (
        review_id                VARCHAR(50),
        order_id                 VARCHAR(50),
        review_score             VARCHAR(50),
        review_comment_title     NVARCHAR(255),
        review_comment_message   NVARCHAR(MAX),
        review_creation_date     VARCHAR(50),
        review_answer_timestamp  VARCHAR(50)
    );
END;
GO

/*==============================================================
  8. SELLERS
==============================================================*/

IF OBJECT_ID('bronze.sellers', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.sellers
    (
        seller_id                VARCHAR(50),
        seller_zip_code_prefix   VARCHAR(20),
        seller_city              NVARCHAR(100),
        seller_state             VARCHAR(10)
    );
END;
GO

/*==============================================================
  9. GEOLOCATION
==============================================================*/

IF OBJECT_ID('bronze.geolocation', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.geolocation
    (
        geolocation_zip_code_prefix   VARCHAR(20),
        geolocation_lat               VARCHAR(50),
        geolocation_lng               VARCHAR(50),
        geolocation_city              NVARCHAR(100),
        geolocation_state             VARCHAR(10)
    );
END;
GO

/*==============================================================
  10. PRODUCT CATEGORY TRANSLATION
==============================================================*/

IF OBJECT_ID('bronze.product_category_translation', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.product_category_translation
    (
        product_category_name           NVARCHAR(255),
        product_category_name_english   NVARCHAR(255)
    );
END;
GO

/*==============================================================
  11. VERIFY BRONZE TABLES
==============================================================*/

SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables t
INNER JOIN sys.schemas s
    ON t.schema_id = s.schema_id
WHERE s.name = 'bronze'
ORDER BY t.name;
GO
