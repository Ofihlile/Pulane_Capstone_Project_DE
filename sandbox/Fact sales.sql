SELECT
    session_id,
    status,
    command,
    wait_type,
    wait_time,
    blocking_session_id,
    total_elapsed_time
FROM sys.dm_exec_requests
WHERE session_id <> @@SPID;

SELECT
    r.session_id,
    r.status,
    r.command,
    r.wait_type,
    r.blocking_session_id,
    r.total_elapsed_time,
    DB_NAME(r.database_id) AS database_name,
    s.text AS running_sql
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) s
WHERE r.session_id IN (78, 85);

SELECT
    session_id,
    status,
    wait_type,
    wait_time,
    cpu_time,
    total_elapsed_time,
    reads,
    logical_reads,
    writes,
    percent_complete
FROM sys.dm_exec_requests
WHERE session_id = 85;

use olist_dwh





SET NOCOUNT ON;
SET XACT_ABORT ON;

/*====================================================
  STEP 1: PREPARE CUSTOMER DAILY LOCATIONS
====================================================*/

IF OBJECT_ID('tempdb..#CustomerDailyLocations') IS NOT NULL
    DROP TABLE #CustomerDailyLocations;

WITH RankedLocations AS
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
FROM RankedLocations
WHERE rn = 1;

CREATE CLUSTERED INDEX IX_DailyLocations
ON #CustomerDailyLocations
(
    customer_unique_id,
    effective_date
);


/*====================================================
  STEP 2: CALCULATE CUSTOMER SCD2 VERSIONS
====================================================*/

IF OBJECT_ID('tempdb..#CustomerVersions') IS NOT NULL
    DROP TABLE #CustomerVersions;

WITH VersionDates AS
(
    SELECT
        *,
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
(
    customer_unique_id,
    effective_date
);


/*====================================================
  STEP 3: PREPARE ORDER CONTEXT
====================================================*/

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


/*====================================================
  STEP 4: PREPARE LATEST REVIEW PER ORDER
====================================================*/

IF OBJECT_ID('tempdb..#LatestReviews') IS NOT NULL
    DROP TABLE #LatestReviews;

WITH RankedReviews AS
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
)
SELECT
    order_id,
    review_score
INTO #LatestReviews
FROM RankedReviews
WHERE rn = 1;

CREATE UNIQUE CLUSTERED INDEX IX_LatestReviews
ON #LatestReviews(order_id);


/*====================================================
  STEP 5: PREPARE PAYMENTS PER ORDER
====================================================*/

IF OBJECT_ID('tempdb..#OrderPayments') IS NOT NULL
    DROP TABLE #OrderPayments;

SELECT
    order_id,
    SUM(payment_value) AS payment_value
INTO #OrderPayments
FROM silver.order_payments
GROUP BY order_id;

CREATE UNIQUE CLUSTERED INDEX IX_OrderPayments
ON #OrderPayments(order_id);


/*====================================================
  STEP 6: REBUILD GOLD TABLES
====================================================*/

BEGIN TRY

    BEGIN TRANSACTION;

    IF EXISTS
    (
        SELECT customer_unique_id
        FROM #CustomerVersions
        GROUP BY customer_unique_id
        HAVING SUM(is_current) <> 1
    )
    BEGIN
        THROW 50001,
        'Customer SCD2 validation failed.',
        1;
    END;

    DELETE FROM gold.fact_sales;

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


    /*================================================
      STEP 7: LOAD FACT SALES
    ================================================*/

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

    INNER JOIN #OrderContext oc
        ON oi.order_id = oc.order_id

    INNER JOIN gold.dim_customer dc
        ON dc.customer_unique_id = oc.customer_unique_id
       AND oc.purchase_date BETWEEN
           dc.effective_date AND dc.expiry_date

    INNER JOIN gold.dim_product dp
        ON oi.product_id = dp.product_id

    INNER JOIN gold.dim_seller ds
        ON oi.seller_id = ds.seller_id

    INNER JOIN gold.dim_date dd
        ON oc.purchase_date = dd.full_date

    LEFT JOIN #LatestReviews rv
        ON oi.order_id = rv.order_id

    LEFT JOIN #OrderPayments pay
        ON oi.order_id = pay.order_id;


    /*================================================
      STEP 8: VALIDATE BEFORE COMMIT
    ================================================*/

    IF (SELECT COUNT(*) FROM gold.fact_sales) <>
       (SELECT COUNT(*) FROM silver.order_items)
    BEGIN
        THROW 50002,
        'Fact Sales row count does not match Silver.',
        1;
    END;

    COMMIT TRANSACTION;

    PRINT 'Customer SCD2 and Fact Sales loaded successfully.';

END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;


/*====================================================
  STEP 9: DISPLAY RESULTS
====================================================*/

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