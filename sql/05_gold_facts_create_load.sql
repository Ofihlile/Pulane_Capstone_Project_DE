
USE olist_dwh;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

------------------------------------------------------------
-- 1. CREATE FACT SALES
------------------------------------------------------------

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

        CONSTRAINT UQ_fact_sales_order_item
            UNIQUE (order_id, order_item_id),

        CONSTRAINT FK_sales_customer
            FOREIGN KEY (customer_key)
            REFERENCES gold.dim_customer(customer_key),

        CONSTRAINT FK_sales_product
            FOREIGN KEY (product_key)
            REFERENCES gold.dim_product(product_key),

        CONSTRAINT FK_sales_seller
            FOREIGN KEY (seller_key)
            REFERENCES gold.dim_seller(seller_key),

        CONSTRAINT FK_sales_date
            FOREIGN KEY (order_date_key)
            REFERENCES gold.dim_date(date_key)
    );
END;
GO

------------------------------------------------------------
-- 2. CREATE FACT PAYMENTS
------------------------------------------------------------

IF OBJECT_ID('gold.fact_payments', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_payments
    (
        payment_key INT IDENTITY(1,1) PRIMARY KEY,
        order_id VARCHAR(50) NOT NULL,
        payment_sequential INT NOT NULL,
        customer_key INT NOT NULL,
        order_date_key INT NOT NULL,
        payment_type VARCHAR(50) NULL,
        payment_installments INT NULL,
        payment_value DECIMAL(18,2) NOT NULL,

        CONSTRAINT UQ_fact_payments_order_payment
            UNIQUE (order_id, payment_sequential),

        CONSTRAINT FK_payments_customer
            FOREIGN KEY (customer_key)
            REFERENCES gold.dim_customer(customer_key),

        CONSTRAINT FK_payments_date
            FOREIGN KEY (order_date_key)
            REFERENCES gold.dim_date(date_key)
    );
END;
GO

------------------------------------------------------------
-- 3. CREATE FACT REVIEWS
------------------------------------------------------------

IF OBJECT_ID('gold.fact_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_reviews
    (
        review_key INT IDENTITY(1,1) PRIMARY KEY,
        review_id VARCHAR(50) NOT NULL,
        order_id VARCHAR(50) NOT NULL,
        customer_key INT NOT NULL,
        order_date_key INT NOT NULL,
        review_score TINYINT NULL,
        comment_title NVARCHAR(255) NULL,
        comment_message NVARCHAR(MAX) NULL,
        creation_ts DATETIME2 NULL,
        answer_ts DATETIME2 NULL,

        CONSTRAINT UQ_fact_reviews_review_id
            UNIQUE (review_id),

        CONSTRAINT FK_reviews_customer
            FOREIGN KEY (customer_key)
            REFERENCES gold.dim_customer(customer_key),

        CONSTRAINT FK_reviews_date
            FOREIGN KEY (order_date_key)
            REFERENCES gold.dim_date(date_key)
    );
END;
GO

------------------------------------------------------------
-- 4. LOAD ALL FACT TABLES
------------------------------------------------------------

BEGIN TRY

    BEGIN TRANSACTION;

    PRINT 'Starting Gold fact loads...';

    DELETE FROM gold.fact_sales;
    DELETE FROM gold.fact_payments;
    DELETE FROM gold.fact_reviews;

    --------------------------------------------------------
    -- 4.1 PREPARE ORDER CONTEXT
    --------------------------------------------------------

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

    --------------------------------------------------------
    -- 5. LOAD FACT SALES
    -- Grain: one row per order item
    --------------------------------------------------------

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
        COALESCE(dc.customer_key, -1),
        COALESCE(dp.product_key, -1),
        COALESCE(ds.seller_key, -1),
        dd.date_key,
        oi.price,
        oi.freight_value

    FROM silver.order_items oi

    INNER JOIN #OrderContext oc
        ON oi.order_id = oc.order_id

    LEFT JOIN gold.dim_customer dc
        ON dc.customer_unique_id = oc.customer_unique_id
       AND oc.purchase_date BETWEEN
           dc.effective_date AND dc.expiry_date

    LEFT JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    LEFT JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON oc.purchase_date = dd.full_date;

    --------------------------------------------------------
    -- 5.1 VALIDATE FACT SALES
    --------------------------------------------------------

    IF (SELECT COUNT(*) FROM gold.fact_sales) <>
       (SELECT COUNT(*) FROM silver.order_items)
        THROW 50001,
        'Fact Sales row count does not match Silver.', 1;

    IF (SELECT SUM(price) FROM gold.fact_sales) <>
       (SELECT SUM(price) FROM silver.order_items)
        THROW 50002,
        'Fact Sales price total does not match Silver.', 1;

    IF (SELECT SUM(freight_value) FROM gold.fact_sales) <>
       (SELECT SUM(freight_value) FROM silver.order_items)
        THROW 50003,
        'Fact Sales freight total does not match Silver.', 1;

    --------------------------------------------------------
    -- 6. LOAD FACT PAYMENTS
    -- Grain: one row per payment line
    --------------------------------------------------------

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
        COALESCE(dc.customer_key, -1),
        dd.date_key,
        p.payment_type,
        p.payment_installments,
        p.payment_value

    FROM silver.order_payments p

    INNER JOIN #OrderContext oc
        ON p.order_id = oc.order_id

    LEFT JOIN gold.dim_customer dc
        ON dc.customer_unique_id = oc.customer_unique_id
       AND oc.purchase_date BETWEEN
           dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_date dd
        ON oc.purchase_date = dd.full_date;

    --------------------------------------------------------
    -- 6.1 VALIDATE FACT PAYMENTS
    --------------------------------------------------------

    IF (SELECT COUNT(*) FROM gold.fact_payments) <>
       (SELECT COUNT(*) FROM silver.order_payments)
        THROW 50004,
        'Fact Payments row count does not match Silver.', 1;

    IF (SELECT SUM(payment_value) FROM gold.fact_payments) <>
       (SELECT SUM(payment_value) FROM silver.order_payments)
        THROW 50005,
        'Fact Payments total does not match Silver.', 1;

    --------------------------------------------------------
    -- 7. PREPARE DEDUPLICATED REVIEWS
    -- Grain: one row per review ID
    --------------------------------------------------------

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
                    oc.purchase_date,
                    oc.order_id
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

    --------------------------------------------------------
    -- 8. LOAD FACT REVIEWS
    --------------------------------------------------------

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
        COALESCE(dc.customer_key, -1),
        dd.date_key,
        r.review_score,
        r.comment_title,
        r.comment_message,
        r.creation_ts,
        r.answer_ts

    FROM #DeduplicatedReviews r

    LEFT JOIN gold.dim_customer dc
        ON dc.customer_unique_id = r.customer_unique_id
       AND r.purchase_date BETWEEN
           dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_date dd
        ON dd.full_date = r.purchase_date;

    --------------------------------------------------------
    -- 8.1 VALIDATE FACT REVIEWS
    --------------------------------------------------------

    IF (SELECT COUNT(*) FROM gold.fact_reviews) <>
       (SELECT COUNT(DISTINCT review_id)
        FROM silver.order_reviews)
        THROW 50006,
        'Fact Reviews row count does not match Silver.', 1;

    --------------------------------------------------------
    -- 9. COMMIT ALL FACT LOADS
    --------------------------------------------------------

    COMMIT TRANSACTION;

    PRINT 'All three Gold fact tables loaded successfully.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO

------------------------------------------------------------
-- 10. DISPLAY FACT LOAD RESULTS
------------------------------------------------------------

SELECT
    COUNT(*) AS fact_sales_records,
    COUNT(DISTINCT order_id) AS unique_orders,
    SUM(price) AS total_sales,
    SUM(freight_value) AS total_freight
FROM gold.fact_sales;

SELECT
    COUNT(*) AS payment_records,
    COUNT(DISTINCT order_id) AS unique_orders,
    SUM(payment_value) AS total_payment_value
FROM gold.fact_payments;

SELECT
    COUNT(*) AS review_records,
    COUNT(DISTINCT review_id) AS unique_review_ids,
    COUNT(DISTINCT order_id) AS unique_orders,
    AVG(CAST(review_score AS DECIMAL(5,2)))
        AS average_review_score
FROM gold.fact_reviews;
