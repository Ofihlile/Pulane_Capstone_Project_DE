----Sales fact table
SET NOCOUNT ON;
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

    CREATE CLUSTERED INDEX IX_CustomerDailyLocations
    ON #CustomerDailyLocations
    (customer_unique_id, effective_date);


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

    CREATE CLUSTERED INDEX IX_CustomerVersions
    ON #CustomerVersions
    (customer_unique_id, effective_date);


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
        'Customer SCD Type 2 validation failed.',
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


    /* STEP 6: Prepare order context */

    IF OBJECT_ID('tempdb..#OrderContext') IS NOT NULL
        DROP TABLE #OrderContext;

    SELECT
        o.order_id,
        c.customer_unique_id,
        CAST(o.purchase_ts AS DATE) AS purchase_date
    INTO #OrderContext
    FROM silver.orders o
    INNER JOIN silver.customers c
        ON o.customer_id = c.customer_id;

    CREATE UNIQUE CLUSTERED INDEX IX_OrderContext
    ON #OrderContext(order_id);


    /* STEP 7: Load Fact Sales - sales fields only */

    INSERT INTO gold.fact_sales
    (
        order_id,
        order_item_id,
        customer_key,
        product_key,
        seller_key,
        order_date_key,
        price,
        freight_value
    )
    SELECT
        oi.order_id,
        oi.order_item_id,
        dc.customer_key,
        dp.product_key,
        ds.seller_key,
        dd.date_key,
        oi.price,
        oi.freight_value
    FROM silver.order_items oi

    INNER JOIN #OrderContext oc
        ON oi.order_id = oc.order_id

    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = oc.customer_unique_id
       AND oc.purchase_date
           BETWEEN dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON oc.purchase_date = dd.full_date;


    /* STEP 8: Validate Fact Sales row count */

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


/* STEP 9: Display validation results */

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

----------------------------------------------------Payment fact table


IF OBJECT_ID('gold.fact_payments', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_payments
    (
        payment_key INT IDENTITY(1,1) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        payment_sequential INT NOT NULL,
        customer_key INT NOT NULL,
        order_date_key INT NOT NULL,
        payment_type VARCHAR(50) NULL,
        payment_installments INT NULL,
        payment_value DECIMAL(18,2) NOT NULL,

        CONSTRAINT PK_fact_payments
            PRIMARY KEY (payment_key),

        CONSTRAINT UQ_fact_payments_order_payment
            UNIQUE (order_id, payment_sequential)
    );
END;

---Independent Fact Payments load script



SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    /* STEP 1: Prepare order context */

    IF OBJECT_ID('tempdb..#OrderContext') IS NOT NULL
        DROP TABLE #OrderContext;

    SELECT
        o.order_id,
        c.customer_unique_id,
        CAST(o.purchase_ts AS DATE) AS purchase_date
    INTO #OrderContext
    FROM silver.orders o
    INNER JOIN silver.customers c
        ON o.customer_id = c.customer_id;

    CREATE UNIQUE CLUSTERED INDEX IX_OrderContext
        ON #OrderContext(order_id);


    /* STEP 2: Clear existing Fact Payments records */

    DELETE FROM gold.fact_payments;


    /* STEP 3: Load Fact Payments */

    INSERT INTO gold.fact_payments
    (
        order_id,
        payment_sequential,
        customer_key,
        order_date_key,
        payment_type,
        payment_installments,
        payment_value
    )
    SELECT
        p.order_id,
        p.payment_sequential,
        dc.customer_key,
        dd.date_key,
        p.payment_type,
        p.payment_installments,
        p.payment_value

    FROM silver.order_payments p

    INNER JOIN #OrderContext oc
        ON p.order_id = oc.order_id

    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = oc.customer_unique_id
       AND oc.purchase_date
           BETWEEN dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_date dd
        ON oc.purchase_date = dd.full_date;


    /* STEP 4: Validate payment row count */

    IF (SELECT COUNT(*) FROM gold.fact_payments) <>
       (SELECT COUNT(*) FROM silver.order_payments)
    BEGIN
        THROW 50001,
        'Fact Payments row count does not match Silver.',
        1;
    END;


    /* STEP 5: Validate payment total */

    IF EXISTS
    (
        SELECT 1
        WHERE
            (SELECT SUM(payment_value)
             FROM gold.fact_payments)
            <>
            (SELECT SUM(payment_value)
             FROM silver.order_payments)
    )
    BEGIN
        THROW 50002,
        'Fact Payments total does not match Silver.',
        1;
    END;


    /* STEP 6: Commit */

    COMMIT TRANSACTION;

    PRINT 'Fact Payments loaded successfully.';

END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;


/* STEP 7: Display validation results */

SELECT
    COUNT(*) AS payment_records,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(DISTINCT CONCAT(order_id, '-', payment_sequential))
        AS unique_payment_lines,
    SUM(payment_value) AS total_payment_value
FROM gold.fact_payments;

------Reviews fact

IF OBJECT_ID('gold.fact_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_reviews
    (
        review_key INT IDENTITY(1,1) NOT NULL,
        review_id VARCHAR(50) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        customer_key INT NOT NULL,
        order_date_key INT NOT NULL,
        review_score TINYINT NULL,
        comment_title NVARCHAR(255) NULL,
        comment_message NVARCHAR(MAX) NULL,
        creation_ts DATETIME2 NULL,
        answer_ts DATETIME2 NULL,

        CONSTRAINT PK_fact_reviews
            PRIMARY KEY (review_key),

        CONSTRAINT UQ_fact_reviews_review_id
            UNIQUE (review_id)
    );
END;




SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    /* STEP 1: Prepare order context */

    IF OBJECT_ID('tempdb..#OrderContext') IS NOT NULL
        DROP TABLE #OrderContext;

    SELECT
        o.order_id,
        c.customer_unique_id,
        CAST(o.purchase_ts AS DATE) AS purchase_date
    INTO #OrderContext
    FROM silver.orders o
    INNER JOIN silver.customers c
        ON o.customer_id = c.customer_id;

    CREATE UNIQUE CLUSTERED INDEX IX_OrderContext
        ON #OrderContext(order_id);


    /* STEP 2: Clear existing Fact Reviews records */

    DELETE FROM gold.fact_reviews;


    /* STEP 3: Load Fact Reviews */

    INSERT INTO gold.fact_reviews
    (
        review_id,
        order_id,
        customer_key,
        order_date_key,
        review_score,
        comment_title,
        comment_message,
        creation_ts,
        answer_ts
    )
    SELECT
        r.review_id,
        r.order_id,
        dc.customer_key,
        dd.date_key,
        r.review_score,
        r.comment_title,
        r.comment_message,
        r.creation_ts,
        r.answer_ts

    FROM silver.order_reviews r

    INNER JOIN #OrderContext oc
        ON r.order_id = oc.order_id

    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = oc.customer_unique_id
       AND oc.purchase_date
           BETWEEN dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_date dd
        ON oc.purchase_date = dd.full_date;


    /* STEP 4: Validate review row count */

    IF (SELECT COUNT(*) FROM gold.fact_reviews) <>
       (SELECT COUNT(*) FROM silver.order_reviews)
    BEGIN
        THROW 50001,
        'Fact Reviews row count does not match Silver.',
        1;
    END;


    /* STEP 5: Validate unique review IDs */

    IF EXISTS
    (
        SELECT review_id
        FROM gold.fact_reviews
        GROUP BY review_id
        HAVING COUNT(*) > 1
    )
    BEGIN
        THROW 50002,
        'Duplicate review IDs found in Fact Reviews.',
        1;
    END;


    /* STEP 6: Commit */

    COMMIT TRANSACTION;

    PRINT 'Fact Reviews loaded successfully.';

END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;


/* STEP 7: Display validation results */

SELECT
    COUNT(*) AS review_records,
    COUNT(DISTINCT review_id) AS unique_review_ids,
    COUNT(DISTINCT order_id) AS unique_orders,
    AVG(CAST(review_score AS DECIMAL(10,2))) AS average_review_score
FROM gold.fact_reviews;


SELECT
    review_id,
    COUNT(*) AS duplicate_count
FROM silver.order_reviews
GROUP BY review_id
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;

SELECT *
FROM silver.order_reviews
WHERE review_id = '00130cbe1f9d422698c812ed8ded1919';

SELECT *
FROM silver.order_reviews
WHERE review_id IN (
    '08528f70f579f0c830189efc523d2182',
    '0c76e7a547a531e7bf9f0b99cba071c1',
    '2172867fd5b1a55f98fe4608e1547b4b'
)
ORDER BY review_id, creation_ts, order_id;

SELECT
    r.review_id,
    r.order_id,
    o.customer_id,
    c.customer_unique_id,
    o.purchase_ts
FROM silver.order_reviews r
JOIN silver.orders o
    ON r.order_id = o.order_id
JOIN silver.customers c
    ON o.customer_id = c.customer_id
WHERE r.review_id IN (
    '08528f70f579f0c830189efc523d2182',
    '0c76e7a547a531e7bf9f0b99cba071c1',
    '2172867fd5b1a55f98fe4608e1547b4b',
    '00130cbe1f9d422698c812ed8ded1919'
)
ORDER BY r.review_id, o.purchase_ts;

SELECT
    COUNT(*) AS duplicate_review_ids,
    SUM(review_count - 1) AS excess_records
FROM (
    SELECT
        review_id,
        COUNT(*) AS review_count
    FROM silver.order_reviews
    GROUP BY review_id
    HAVING COUNT(*) > 1
) d;

---Review load script

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- 1. Prepare one customer/order record per order
    IF OBJECT_ID('tempdb..#OrderContext') IS NOT NULL
        DROP TABLE #OrderContext;

    SELECT
        o.order_id,
        c.customer_unique_id,
        CAST(o.purchase_ts AS DATE) AS purchase_date
    INTO #OrderContext
    FROM silver.orders o
    INNER JOIN silver.customers c
        ON o.customer_id = c.customer_id;

    CREATE UNIQUE CLUSTERED INDEX IX_OrderContext
        ON #OrderContext(order_id);

    -- 2. Select one order per review ID.
    -- Earliest purchase date wins.
    IF OBJECT_ID('tempdb..#DeduplicatedReviews') IS NOT NULL
        DROP TABLE #DeduplicatedReviews;

    WITH RankedReviews AS
    (
        SELECT
            r.review_id,
            r.order_id,
            r.review_score,
            r.comment_title,
            r.comment_message,
            r.creation_ts,
            r.answer_ts,
            oc.customer_unique_id,
            oc.purchase_date,

            ROW_NUMBER() OVER
            (
                PARTITION BY r.review_id
                ORDER BY
                    oc.purchase_date ASC,
                    oc.order_id ASC
            ) AS rn

        FROM silver.order_reviews r
        INNER JOIN #OrderContext oc
            ON r.order_id = oc.order_id
    )
    SELECT
        review_id,
        order_id,
        review_score,
        comment_title,
        comment_message,
        creation_ts,
        answer_ts,
        customer_unique_id,
        purchase_date
    INTO #DeduplicatedReviews
    FROM RankedReviews
    WHERE rn = 1;

    CREATE UNIQUE CLUSTERED INDEX IX_DeduplicatedReviews
        ON #DeduplicatedReviews(review_id);

    -- 3. Clear existing Gold records
    DELETE FROM gold.fact_reviews;

    -- 4. Load one record per review ID
    INSERT INTO gold.fact_reviews
    (
        review_id,
        order_id,
        customer_key,
        order_date_key,
        review_score,
        comment_title,
        comment_message,
        creation_ts,
        answer_ts
    )
    SELECT
        r.review_id,
        r.order_id,
        dc.customer_key,
        dd.date_key,
        r.review_score,
        r.comment_title,
        r.comment_message,
        r.creation_ts,
        r.answer_ts
    FROM #DeduplicatedReviews r
    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = r.customer_unique_id
        AND r.purchase_date BETWEEN dc.effective_date
                                AND dc.expiry_date
    INNER JOIN gold.dim_date dd
        ON dd.full_date = r.purchase_date;

    -- 5. Validate the load
    DECLARE @ExpectedRows INT;
    DECLARE @LoadedRows INT;

    SELECT @ExpectedRows = COUNT(DISTINCT review_id)
    FROM silver.order_reviews;

    SELECT @LoadedRows = COUNT(*)
    FROM gold.fact_reviews;

    IF @LoadedRows <> @ExpectedRows
        THROW 50001,
              'Fact Reviews row count does not match distinct Silver review IDs.',
              1;

    IF EXISTS
    (
        SELECT review_id
        FROM gold.fact_reviews
        GROUP BY review_id
        HAVING COUNT(*) > 1
    )
        THROW 50002,
              'Duplicate review IDs found in Fact Reviews.',
              1;

    COMMIT TRANSACTION;

    -- 6. Display results
    SELECT
        COUNT(*) AS total_reviews,
        COUNT(DISTINCT review_id) AS unique_review_ids,
        COUNT(DISTINCT order_id) AS unique_orders,
        AVG(CAST(review_score AS DECIMAL(5,2))) AS average_review_score
    FROM gold.fact_reviews;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;



USE olist_dwh;
GO

SELECT 'customers' AS table_name,
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.customers) AS staging_rows,
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.customers) AS bronze_rows
UNION ALL
SELECT 'geolocation',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.geolocation),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.geolocation)
UNION ALL
SELECT 'order_items',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.order_items),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.order_items)
UNION ALL
SELECT 'order_payments',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.order_payments),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.order_payments)
UNION ALL
SELECT 'order_reviews',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.order_reviews),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.order_reviews)
UNION ALL
SELECT 'orders',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.orders),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.orders)
UNION ALL
SELECT 'products',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.products),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.products)
UNION ALL
SELECT 'sellers',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.sellers),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.sellers)
UNION ALL
SELECT 'product_category_name_translation',
       (SELECT COUNT_BIG(*) FROM olist_stg.bronze.product_category_translation),
       (SELECT COUNT_BIG(*) FROM olist_dwh.bronze.product_category_translation);

USE olist_dwh;
GO

EXEC sp_help 'bronze.order_payments';
EXEC sp_help 'bronze.order_reviews';

USE olist_stg;
GO

SELECT
    'order_payments' AS table_name,
    COUNT_BIG(*) AS total_rows
FROM bronze.order_payments

UNION ALL

SELECT
    'order_reviews',
    COUNT_BIG(*)
FROM bronze.order_reviews;
GO

USE olist_dwh;
GO

SELECT
    'order_payments' AS table_name,
    COUNT_BIG(*) AS total_rows
FROM bronze.order_payments

UNION ALL

SELECT
    'order_reviews',
    COUNT_BIG(*)
FROM bronze.order_reviews;

SELECT
    COUNT(*) AS duplicate_review_ids
FROM (
    SELECT review_id
    FROM silver.order_reviews
    GROUP BY review_id
    HAVING COUNT(*) > 1
) d;

EXEC sp_help 'silver.order_reviews';


USE olist_dwh;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Build a deduplicated copy of Silver reviews
    IF OBJECT_ID('tempdb..#CleanReviews') IS NOT NULL
        DROP TABLE #CleanReviews;

    WITH RankedReviews AS
    (
        SELECT
            r.review_id,
            r.order_id,
            r.review_score,
            r.comment_title,
            r.comment_message,
            r.creation_ts,
            r.answer_ts,
            ROW_NUMBER() OVER
            (
                PARTITION BY r.review_id
                ORDER BY
                    o.purchase_ts ASC,
                    r.order_id ASC
            ) AS rn
        FROM silver.order_reviews r
        INNER JOIN silver.orders o
            ON r.order_id = o.order_id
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

    -- Confirm no review IDs were lost because of missing orders
    IF (SELECT COUNT(*) FROM #CleanReviews) <>
       (SELECT COUNT(DISTINCT review_id)
        FROM silver.order_reviews)
        THROW 50001,
              'Deduplication validation failed.',
              1;

    -- Remove the old composite primary key
    ALTER TABLE silver.order_reviews
    DROP CONSTRAINT PK__order_re__E4EDABB2FBC2B89C;

    -- Replace existing Silver data
    DELETE FROM silver.order_reviews;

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

    -- Create primary key on review_id only
    ALTER TABLE silver.order_reviews
    ADD CONSTRAINT PK_silver_order_reviews
        PRIMARY KEY CLUSTERED (review_id);

    COMMIT TRANSACTION;

    SELECT
        COUNT(*) AS total_reviews,
        COUNT(DISTINCT review_id) AS unique_review_ids
    FROM silver.order_reviews;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;


SELECT
    zip_code_prefix,
    COUNT(*) AS record_count
FROM silver.geolocation
GROUP BY zip_code_prefix
HAVING COUNT(*) > 1;

EXEC sp_help 'silver.geolocation';



USE olist_dwh;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID('tempdb..#CleanGeolocation') IS NOT NULL
        DROP TABLE #CleanGeolocation;

    WITH RankedLocations AS
    (
        SELECT
            zip_code_prefix,
            latitude,
            longitude,
            city,
            state,
            ROW_NUMBER() OVER
            (
                PARTITION BY zip_code_prefix
                ORDER BY
                    city,
                    state,
                    latitude,
                    longitude
            ) AS rn
        FROM silver.geolocation
    ),
    AveragedCoordinates AS
    (
        SELECT
            zip_code_prefix,
            AVG(latitude) AS latitude,
            AVG(longitude) AS longitude
        FROM silver.geolocation
        GROUP BY zip_code_prefix
    )
    SELECT
        r.zip_code_prefix,
        a.latitude,
        a.longitude,
        r.city,
        r.state
    INTO #CleanGeolocation
    FROM RankedLocations r
    INNER JOIN AveragedCoordinates a
        ON r.zip_code_prefix = a.zip_code_prefix
    WHERE r.rn = 1;

    DELETE FROM silver.geolocation;

    INSERT INTO silver.geolocation
    (
        zip_code_prefix,
        latitude,
        longitude,
        city,
        state
    )
    SELECT
        zip_code_prefix,
        latitude,
        longitude,
        city,
        state
    FROM #CleanGeolocation;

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


SELECT 'dim_customer' AS dimension_name,
       COUNT(*) AS invalid_rows
FROM gold.dim_customer
WHERE customer_unique_id IS NULL

UNION ALL

SELECT 'dim_product',
       COUNT(*)
FROM gold.dim_product
WHERE product_id IS NULL

UNION ALL

SELECT 'dim_seller',
       COUNT(*)
FROM gold.dim_seller
WHERE seller_id IS NULL

UNION ALL

SELECT 'dim_date',
       COUNT(*)
FROM gold.dim_date
WHERE full_date IS NULL;

SELECT 'dim_customer' AS dimension_name,
       COUNT(*) AS total_rows,
       COUNT(DISTINCT customer_key) AS unique_keys
FROM gold.dim_customer

UNION ALL

SELECT 'dim_product',
       COUNT(*),
       COUNT(DISTINCT product_key)
FROM gold.dim_product

UNION ALL

SELECT 'dim_seller',
       COUNT(*),
       COUNT(DISTINCT seller_key)
FROM gold.dim_seller

UNION ALL

SELECT 'dim_date',
       COUNT(*),
       COUNT(DISTINCT date_key)
FROM gold.dim_date;



USE olist_dwh;
GO

SELECT 'fact_sales - customer' AS test_name, COUNT(*) AS orphan_rows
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
WHERE d.date_key IS NULL

UNION ALL

SELECT 'fact_payments - customer', COUNT(*)
FROM gold.fact_payments f
LEFT JOIN gold.dim_customer d
    ON f.customer_key = d.customer_key
WHERE d.customer_key IS NULL

UNION ALL

SELECT 'fact_payments - date', COUNT(*)
FROM gold.fact_payments f
LEFT JOIN gold.dim_date d
    ON f.order_date_key = d.date_key
WHERE d.date_key IS NULL

UNION ALL

SELECT 'fact_reviews - customer', COUNT(*)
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

SELECT
    (SELECT COUNT(*)
     FROM silver.order_items) AS silver_rows,

    (SELECT COUNT(*)
     FROM gold.fact_sales) AS gold_rows,

    (SELECT SUM(price)
     FROM silver.order_items) AS silver_sales_total,

    (SELECT SUM(price)
     FROM gold.fact_sales) AS gold_sales_total,

    (SELECT SUM(price)
     FROM gold.fact_sales)
    -
    (SELECT SUM(price)
     FROM silver.order_items) AS difference;

     USE olist_dwh;
GO

SELECT
    (SELECT COUNT(*) FROM silver.order_payments) AS silver_rows,
    (SELECT COUNT(*) FROM gold.fact_payments) AS gold_rows,
    (SELECT SUM(payment_value) FROM silver.order_payments) AS silver_payment_total,
    (SELECT SUM(payment_value) FROM gold.fact_payments) AS gold_payment_total,
    (SELECT SUM(payment_value) FROM gold.fact_payments) -
    (SELECT SUM(payment_value) FROM silver.order_payments) AS difference;


    USE olist_dwh;
GO

SELECT
    COUNT(*) AS customers_with_invalid_current_count
FROM (
    SELECT customer_unique_id
    FROM gold.dim_customer
    GROUP BY customer_unique_id
    HAVING SUM(CASE WHEN is_current = 1 THEN 1 ELSE 0 END) <> 1
) AS x;

USE olist_dwh;
GO

SELECT
    SUM(CASE WHEN price < 0 THEN 1 ELSE 0 END) AS negative_prices,
    SUM(CASE WHEN freight_value < 0 THEN 1 ELSE 0 END) AS negative_freight
FROM silver.order_items;