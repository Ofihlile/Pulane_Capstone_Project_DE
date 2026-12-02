
/*----------------------------------------------------------------
  SILVER LAYER - CREATE AND LOAD
  Source database: OList_Stg
  Source schema:   bronze
  Target database: olist_dwh
  Target schema:   silver
----------------------------------------------------------------*/

USE olist_dwh;
GO

/*==============================================================
  1. CUSTOMERS
==============================================================*/

IF OBJECT_ID('silver.customers', 'U') IS NULL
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

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    TRUNCATE TABLE silver.customers;

    INSERT INTO silver.customers
    (
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    )
    SELECT DISTINCT
        NULLIF(REPLACE(LTRIM(RTRIM(customer_id)), '"', ''), ''),
        NULLIF(REPLACE(LTRIM(RTRIM(customer_unique_id)), '"', ''), ''),
        NULLIF(REPLACE(LTRIM(RTRIM(customer_zip_code_prefix)), '"', ''), ''),
        NULLIF(REPLACE(LTRIM(RTRIM(customer_city)), '"', ''), ''),
        UPPER(NULLIF(REPLACE(LTRIM(RTRIM(customer_state)), '"', ''), ''))
    FROM OList_Stg.bronze.customers
    WHERE NULLIF(REPLACE(LTRIM(RTRIM(customer_id)), '"', ''), '') IS NOT NULL
      AND NULLIF(REPLACE(LTRIM(RTRIM(customer_unique_id)), '"', ''), '') IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.customers;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  2. GEOLOCATION
==============================================================*/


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
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    TRUNCATE TABLE silver.geolocation;

    ;WITH CleanedGeolocation AS
    (
        SELECT
            RIGHT('00000' + LTRIM(RTRIM(geolocation_zip_code_prefix)), 5) AS zip_code_prefix,

            TRY_CAST(geolocation_lat AS DECIMAL(18,8)) AS latitude,

            TRY_CAST(geolocation_lng AS DECIMAL(18,8)) AS longitude,

            NULLIF(LTRIM(RTRIM(geolocation_city)), '') AS city,

            CASE
                WHEN LEN(LTRIM(RTRIM(geolocation_state))) = 2
                    THEN UPPER(LTRIM(RTRIM(geolocation_state)))
                ELSE NULL
            END AS state

        FROM OList_Stg.bronze.geolocation
        WHERE geolocation_zip_code_prefix IS NOT NULL
    ),

    AveragedCoordinates AS
    (
        SELECT
            zip_code_prefix,
            CAST(AVG(latitude) AS DECIMAL(18,8)) AS latitude,
            CAST(AVG(longitude) AS DECIMAL(18,8)) AS longitude
        FROM CleanedGeolocation
        GROUP BY zip_code_prefix
    ),

    RankedLocations AS
    (
        SELECT
            zip_code_prefix,
            city,
            state,
            ROW_NUMBER() OVER
            (
                PARTITION BY zip_code_prefix
                ORDER BY city, state
            ) AS rn
        FROM CleanedGeolocation
    )

    INSERT INTO silver.geolocation
    (
        zip_code_prefix,
        latitude,
        longitude,
        city,
        state
    )
    SELECT
        a.zip_code_prefix,
        a.latitude,
        a.longitude,
        r.city,
        r.state
    FROM AveragedCoordinates a
    INNER JOIN RankedLocations r
        ON a.zip_code_prefix = r.zip_code_prefix
       AND r.rn = 1
    OPTION (MAXDOP 1);

    COMMIT TRANSACTION;

    SELECT
        COUNT(*) AS total_rows,
        COUNT(DISTINCT zip_code_prefix) AS unique_zip_prefixes
    FROM silver.geolocation;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO

/*==============================================================
  3. SELLERS
==============================================================*/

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
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    TRUNCATE TABLE silver.sellers;

    INSERT INTO silver.sellers
    (
        seller_id,
        zip_code_prefix,
        city,
        state
    )
    SELECT DISTINCT
        LTRIM(RTRIM(seller_id)),
        RIGHT('00000' + LTRIM(RTRIM(seller_zip_code_prefix)), 5),
        LTRIM(RTRIM(seller_city)),
        CASE
            WHEN LEN(LTRIM(RTRIM(seller_state))) = 2
                THEN UPPER(LTRIM(RTRIM(seller_state)))
            ELSE NULL
        END
    FROM OList_Stg.bronze.sellers
    WHERE seller_id IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.sellers;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  4. PRODUCT CATEGORY TRANSLATION
==============================================================*/

USE olist_dwh;
GO

IF OBJECT_ID('silver.product_category_translation', 'U') IS NULL
BEGIN
    CREATE TABLE silver.product_category_translation
    (
        category_name_pt VARCHAR(100) NOT NULL PRIMARY KEY,
        category_name_en VARCHAR(100) NOT NULL
    );
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    TRUNCATE TABLE silver.product_category_translation;

    INSERT INTO silver.product_category_translation
    (
        category_name_pt,
        category_name_en
    )
    SELECT DISTINCT
        LOWER(LTRIM(RTRIM(product_category_name))),
        LOWER(LTRIM(RTRIM(product_category_name_english)))
    FROM OList_Stg.bronze.product_category_translation
    WHERE product_category_name IS NOT NULL
      AND product_category_name_english IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.product_category_translation;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  5. PRODUCTS
==============================================================*/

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
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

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
    FROM OList_Stg.bronze.products p
    LEFT JOIN silver.product_category_translation t
        ON LOWER(LTRIM(RTRIM(p.product_category_name))) = t.category_name_pt
    WHERE p.product_id IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.products;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  6. ORDERS
==============================================================*/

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
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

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
        LTRIM(RTRIM(order_id)),
        LTRIM(RTRIM(customer_id)),
        LOWER(LTRIM(RTRIM(order_status))),
        TRY_CAST(order_purchase_timestamp AS DATETIME2(0)),
        TRY_CAST(order_approved_at AS DATETIME2(0)),
        TRY_CAST(order_delivered_carrier_date AS DATETIME2(0)),
        TRY_CAST(order_delivered_customer_date AS DATETIME2(0)),
        TRY_CAST(order_estimated_delivery_date AS DATETIME2(0)),
        CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END
    FROM OList_Stg.bronze.orders
    WHERE order_id IS NOT NULL
      AND customer_id IS NOT NULL
      AND order_status IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.orders;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  7. ORDER ITEMS
==============================================================*/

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
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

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
        LTRIM(RTRIM(order_id)),
        TRY_CAST(order_item_id AS INT),
        LTRIM(RTRIM(product_id)),
        LTRIM(RTRIM(seller_id)),
        TRY_CAST(shipping_limit_date AS DATETIME2(0)),
        TRY_CAST(price AS DECIMAL(18,2)),
        TRY_CAST(freight_value AS DECIMAL(18,2))
    FROM OList_Stg.bronze.order_items
    WHERE order_id IS NOT NULL
      AND product_id IS NOT NULL
      AND seller_id IS NOT NULL
      AND TRY_CAST(order_item_id AS INT) IS NOT NULL
      AND TRY_CAST(price AS DECIMAL(18,2)) IS NOT NULL
      AND TRY_CAST(freight_value AS DECIMAL(18,2)) IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.order_items;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  8. ORDER PAYMENTS
==============================================================*/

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
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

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
        LTRIM(RTRIM(order_id)),
        TRY_CAST(payment_sequential AS INT),
        LOWER(LTRIM(RTRIM(payment_type))),
        TRY_CAST(payment_installments AS INT),
        TRY_CAST(payment_value AS DECIMAL(18,2))
    FROM OList_Stg.bronze.order_payments
    WHERE order_id IS NOT NULL
      AND TRY_CAST(payment_sequential AS INT) IS NOT NULL
      AND payment_type IS NOT NULL
      AND TRY_CAST(payment_installments AS INT) IS NOT NULL
      AND TRY_CAST(payment_value AS DECIMAL(18,2)) IS NOT NULL;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_loaded
    FROM silver.order_payments;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO


/*==============================================================
  9. ORDER REVIEWS
==============================================================*/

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

        CONSTRAINT PK_silver_order_reviews
            PRIMARY KEY CLUSTERED (review_id)
    );
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    TRUNCATE TABLE silver.order_reviews;

    IF OBJECT_ID('tempdb..#CleanReviews') IS NOT NULL
        DROP TABLE #CleanReviews;

    ;WITH RankedReviews AS
    (
        SELECT
            LTRIM(RTRIM(r.review_id)) AS review_id,
            LTRIM(RTRIM(r.order_id)) AS order_id,
            TRY_CAST(r.review_score AS TINYINT) AS review_score,
            NULLIF(LTRIM(RTRIM(r.review_comment_title)), '') AS comment_title,
            NULLIF(LTRIM(RTRIM(r.review_comment_message)), '') AS comment_message,
            TRY_CAST(r.review_creation_date AS DATETIME2(0)) AS creation_ts,
            TRY_CAST(r.review_answer_timestamp AS DATETIME2(0)) AS answer_ts,

            ROW_NUMBER() OVER
            (
                PARTITION BY LTRIM(RTRIM(r.review_id))
                ORDER BY o.purchase_ts ASC, LTRIM(RTRIM(r.order_id)) ASC
            ) AS rn

        FROM OList_Stg.bronze.order_reviews r
        INNER JOIN silver.orders o
            ON LTRIM(RTRIM(r.order_id)) = o.order_id

        WHERE NULLIF(LTRIM(RTRIM(r.review_id)), '') IS NOT NULL
          AND NULLIF(LTRIM(RTRIM(r.order_id)), '') IS NOT NULL
          AND TRY_CAST(r.review_score AS TINYINT) IS NOT NULL
    )
    SELECT
        review_id,
        order_id,
        review_score,
        comment_title,
        comment_message,
        creation_ts,
        answer_ts
    INTO #CleanReviews
    FROM RankedReviews
    WHERE rn = 1;

    IF (SELECT COUNT(*) FROM #CleanReviews) <>
       (
           SELECT COUNT(DISTINCT LTRIM(RTRIM(review_id)))
           FROM OList_Stg.bronze.order_reviews
           WHERE NULLIF(LTRIM(RTRIM(review_id)), '') IS NOT NULL
             AND NULLIF(LTRIM(RTRIM(order_id)), '') IS NOT NULL
             AND TRY_CAST(review_score AS TINYINT) IS NOT NULL
       )
    BEGIN
        THROW 50001, 'Review load validation failed: some reviews did not match an order.', 1;
    END;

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
    SELECT
        review_id,
        order_id,
        review_score,
        comment_title,
        comment_message,
        creation_ts,
        answer_ts
    FROM #CleanReviews;

    COMMIT TRANSACTION;

    SELECT
        COUNT(*) AS total_reviews,
        COUNT(DISTINCT review_id) AS unique_review_ids
    FROM silver.order_reviews;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
