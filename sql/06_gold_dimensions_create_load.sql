
USE olist_dwh;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

------------------------------------------------------------
-- 1. CREATE GOLD SCHEMA
------------------------------------------------------------

IF NOT EXISTS (
    SELECT 1 FROM sys.schemas WHERE name = 'gold'
)
    EXEC('CREATE SCHEMA gold');
GO

------------------------------------------------------------
-- 2. CREATE DIMENSION TABLES
------------------------------------------------------------

---1 dim_customer table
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
END;
GO

---2 dim_product table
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
END;
GO

-----3. dim_seller table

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
END;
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
END;
GO

------------------------------------------------------------
-- 3. LOAD DIMENSIONS
------------------------------------------------------------

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT 'Starting Gold dimension load...';

    -- Clear facts first, if they already exist
    IF OBJECT_ID('gold.fact_sales', 'U') IS NOT NULL
        DELETE FROM gold.fact_sales;

    IF OBJECT_ID('gold.fact_payments', 'U') IS NOT NULL
        DELETE FROM gold.fact_payments;

    IF OBJECT_ID('gold.fact_reviews', 'U') IS NOT NULL
        DELETE FROM gold.fact_reviews;

    -- Clear dimensions
    DELETE FROM gold.dim_customer;
    DELETE FROM gold.dim_product;
    DELETE FROM gold.dim_seller;
    DELETE FROM gold.dim_date;

    DBCC CHECKIDENT ('gold.dim_customer', RESEED, 0);
    DBCC CHECKIDENT ('gold.dim_product', RESEED, 0);
    DBCC CHECKIDENT ('gold.dim_seller', RESEED, 0);

    --------------------------------------------------------
    -- 4. CUSTOMER SCD TYPE 2
    --------------------------------------------------------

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

    --------------------------------------------------------
    -- 4.1 CUSTOMER VERSION DATES
    --------------------------------------------------------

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

    --------------------------------------------------------
    -- 4.2 VALIDATE CUSTOMER VERSIONS
    --------------------------------------------------------

    IF EXISTS
    (
        SELECT customer_unique_id
        FROM #CustomerVersions
        GROUP BY customer_unique_id
        HAVING SUM(is_current) <> 1
    )
        THROW 50001,
        'Customer SCD Type 2 validation failed.', 1;

    --------------------------------------------------------
    -- 4.3 LOAD CUSTOMER DIMENSION
    --------------------------------------------------------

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

    -- Unknown customer
    SET IDENTITY_INSERT gold.dim_customer ON;

    INSERT INTO gold.dim_customer
    (
        customer_key,
        customer_id,
        customer_unique_id,
        zip_code_prefix,
        city,
        state,
        effective_date,
        expiry_date,
        is_current
    )
    VALUES
    (
        -1, 'UNKNOWN', 'UNKNOWN', NULL,
        'Unknown', NULL, '19000101', '99991231', 1
    );

    SET IDENTITY_INSERT gold.dim_customer OFF;

    --------------------------------------------------------
    -- 5. PRODUCT DIMENSION
    --------------------------------------------------------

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

    SET IDENTITY_INSERT gold.dim_product ON;

    INSERT INTO gold.dim_product
    (
        product_key,
        product_id,
        category_name_pt,
        category_name_en
    )
    VALUES
    (
        -1, 'UNKNOWN', 'Unknown', 'Unknown'
    );

    SET IDENTITY_INSERT gold.dim_product OFF;

    --------------------------------------------------------
    -- 6. SELLER DIMENSION
    --------------------------------------------------------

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

    SET IDENTITY_INSERT gold.dim_seller ON;

    INSERT INTO gold.dim_seller
    (
        seller_key,
        seller_id,
        zip_code_prefix,
        city,
        state
    )
    VALUES
    (
        -1, 'UNKNOWN', NULL, 'Unknown', NULL
    );

    SET IDENTITY_INSERT gold.dim_seller OFF;

    --------------------------------------------------------
    -- 7. DATE DIMENSION
    -- 2016-01-01 TO 2019-12-31
    --------------------------------------------------------

    DECLARE @start_date DATE = '20160101';
    DECLARE @end_date DATE = '20191231';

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
            CONVERT(INT, CONVERT(CHAR(8), @start_date, 112)),
            @start_date,
            YEAR(@start_date),
            DATEPART(QUARTER, @start_date),
            MONTH(@start_date),
            DATENAME(MONTH, @start_date),
            DAY(@start_date),
            DATENAME(WEEKDAY, @start_date)
        );

        SET @start_date = DATEADD(DAY, 1, @start_date);
    END;

    -- Unknown date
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
        -1, '19000101', 1900, 1, 1,
        'Unknown', 1, 'Unknown'
    );

    COMMIT TRANSACTION;

    PRINT 'Gold dimensions loaded successfully.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO

------------------------------------------------------------
-- 8. DIMENSION VALIDATION
------------------------------------------------------------

SELECT
    'dim_customer' AS table_name,
    COUNT(*) AS total_rows
FROM gold.dim_customer

UNION ALL

SELECT 'dim_product', COUNT(*)
FROM gold.dim_product

UNION ALL

SELECT 'dim_seller', COUNT(*)
FROM gold.dim_seller

UNION ALL

SELECT 'dim_date', COUNT(*)
FROM gold.dim_date;

------------------------------------------------------------
-- 9. UNKNOWN ROW VALIDATION
------------------------------------------------------------

SELECT 'dim_customer' AS table_name, COUNT(*) AS unknown_rows
FROM gold.dim_customer WHERE customer_key = -1

UNION ALL

SELECT 'dim_product', COUNT(*)
FROM gold.dim_product WHERE product_key = -1

UNION ALL

SELECT 'dim_seller', COUNT(*)
FROM gold.dim_seller WHERE seller_key = -1

UNION ALL

SELECT 'dim_date', COUNT(*)
FROM gold.dim_date WHERE date_key = -1;

------------------------------------------------------------
-- 10. DATE RANGE VALIDATION
------------------------------------------------------------

SELECT
    MIN(full_date) AS first_date,
    MAX(full_date) AS last_date,
    COUNT(*) AS total_date_rows
FROM gold.dim_date
WHERE date_key <> -1;
