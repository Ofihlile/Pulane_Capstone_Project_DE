USE olist_dwh;
GO

SELECT
    COUNT(*) AS unmatched_reviews
FROM silver.order_reviews r
LEFT JOIN silver.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL;


USE olist_dwh;
GO

SELECT TOP 20
    r.review_id,
    r.order_id
FROM silver.order_reviews r
LEFT JOIN silver.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL;

USE OList_Stg;
GO

SELECT
    COUNT(*) AS matching_bronze_orders
FROM bronze.order_reviews r
INNER JOIN bronze.orders o
    ON r.order_id = o.order_id;

    USE OList_Stg;
GO

SELECT
    r.review_id,
    r.order_id,
    CASE
        WHEN o.order_id IS NULL THEN 'ORDER NOT FOUND'
        ELSE 'ORDER FOUND'
    END AS order_status
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id
WHERE r.review_id = '00032b0141443497c898b3093690af51';


USE OList_Stg;
GO

SELECT
    COUNT(*) AS total_bronze_reviews,
    COUNT(DISTINCT r.review_id) AS distinct_review_ids,
    SUM(
        CASE
            WHEN o.order_id IS NULL THEN 1
            ELSE 0
        END
    ) AS unmatched_review_rows,
    SUM(
        CASE
            WHEN o.order_id IS NOT NULL THEN 1
            ELSE 0
        END
    ) AS matched_review_rows
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id;

    USE OList_Stg;
GO

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS distinct_orders
FROM bronze.orders;

USE OList_Stg;
GO

SELECT TOP 20
    r.order_id,
    COUNT(*) AS review_count
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL
GROUP BY r.order_id
ORDER BY r.order_id;


USE OList_Stg;
GO

SELECT TOP 10
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp
FROM bronze.order_reviews;


USE OList_Stg;
GO

SELECT
    COUNT(*) AS unmatched_reviews
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON LTRIM(RTRIM(r.order_id)) = LTRIM(RTRIM(o.order_id))
WHERE o.order_id IS NULL;


USE OList_Stg;
GO

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS distinct_orders
FROM bronze.orders;

USE OList_Stg;
GO

SELECT DISTINCT TOP 10
    r.order_id
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL;

USE OList_Stg;
GO

SELECT *
FROM bronze.orders
WHERE order_id = '73fc7af87114b39712e6da79b0a377eb';


USE OList_Stg;
GO

SELECT
    r.order_id,
    CASE
        WHEN o.order_id IS NULL THEN 'MISSING FROM BRONZE'
        ELSE 'FOUND IN BRONZE'
    END AS status
FROM
(
    SELECT DISTINCT TOP 10 order_id
    FROM bronze.order_reviews
    WHERE order_id IS NOT NULL
) r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id;

    USE OList_Stg;
GO

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_order_ids,
    SUM(CASE WHEN LEN(order_id) <> 32 THEN 1 ELSE 0 END) AS invalid_length_ids,
    SUM(CASE WHEN order_id IS NULL THEN 1 ELSE 0 END) AS null_order_ids
FROM bronze.orders;

USE OList_Stg;
GO

SELECT TOP 20
    order_id,
    LEN(order_id) AS id_length,
    DATALENGTH(order_id) AS stored_bytes
FROM bronze.orders
WHERE LEN(order_id) <> 32
ORDER BY LEN(order_id);


USE OList_Stg;
GO

SELECT
    COUNT(*) AS quoted_order_ids
FROM bronze.orders
WHERE order_id LIKE '"%';

USE OList_Stg;
GO

SELECT
    COUNT(*) AS matching_orders_after_cleaning
FROM bronze.order_reviews r
INNER JOIN bronze.orders o
    ON r.order_id = REPLACE(o.order_id, '"', '');

    USE OList_Stg;
GO

SELECT COUNT(*) AS unmatched_after_cleaning
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = REPLACE(o.order_id, '"', '')
WHERE o.order_id IS NULL;


USE OList_Stg;
GO

UPDATE bronze.orders
SET order_id = REPLACE(order_id, '"', '')
WHERE order_id LIKE '"%';

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS unique_order_ids,
    SUM(CASE WHEN LEN(order_id) <> 32 THEN 1 ELSE 0 END) AS invalid_length_ids
FROM bronze.orders;
GO

USE OList_Stg;
GO

SELECT COUNT(*) AS unmatched_reviews
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL;

USE OList_Stg;
GO

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS unique_order_ids,
    SUM(CASE WHEN LEN(order_id) <> 32 THEN 1 ELSE 0 END) AS invalid_ids
FROM bronze.orders;

SELECT COUNT(*) AS unmatched_reviews
FROM bronze.order_reviews r
LEFT JOIN bronze.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL;