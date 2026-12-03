
USE OList_Stg;
GO

/*==============================================================
  BRONZE DATA QUALITY TEST 1
  Validate source CSV row counts against Bronze tables
==============================================================*/

SELECT
    table_name,
    expected_rows,
    actual_rows,
    actual_rows - expected_rows AS row_difference,
    CASE
        WHEN actual_rows = expected_rows THEN 'PASS'
        ELSE 'FAIL'
    END AS test_result
FROM
(
    SELECT
        'customers' AS table_name,
        99441 AS expected_rows,
        (SELECT COUNT(*) FROM bronze.customers) AS actual_rows

    UNION ALL

    SELECT
        'geolocation',
        1000163,
        (SELECT COUNT(*) FROM bronze.geolocation)

    UNION ALL

    SELECT
        'order_items',
        112650,
        (SELECT COUNT(*) FROM bronze.order_items)

    UNION ALL

    SELECT
        'order_payments',
        103886,
        (SELECT COUNT(*) FROM bronze.order_payments)

    UNION ALL

    SELECT
        'order_reviews',
        99224,
        (SELECT COUNT(*) FROM bronze.order_reviews)

    UNION ALL

    SELECT
        'orders',
        99441,
        (SELECT COUNT(*) FROM bronze.orders)

    UNION ALL

    SELECT
        'products',
        32951,
        (SELECT COUNT(*) FROM bronze.products)

    UNION ALL

    SELECT
        'sellers',
        3095,
        (SELECT COUNT(*) FROM bronze.sellers)

    UNION ALL

    SELECT
        'product_category_translation',
        71,
        (SELECT COUNT(*) FROM bronze.product_category_translation)
) AS BronzeCounts
ORDER BY table_name;
GO