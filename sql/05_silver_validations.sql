-----------------------------------------------------------1. Row count validation-----------------------------------------------------

USE olist_dwh;
GO

SELECT 'customers' AS table_name, COUNT(*) AS total_rows
FROM silver.customers

UNION ALL
SELECT 'geolocation', COUNT(*)
FROM silver.geolocation

UNION ALL
SELECT 'sellers', COUNT(*)
FROM silver.sellers

UNION ALL
SELECT 'product_category_translation', COUNT(*)
FROM silver.product_category_translation

UNION ALL
SELECT 'products', COUNT(*)
FROM silver.products

UNION ALL
SELECT 'orders', COUNT(*)
FROM silver.orders

UNION ALL
SELECT 'order_items', COUNT(*)
FROM silver.order_items

UNION ALL
SELECT 'order_payments', COUNT(*)
FROM silver.order_payments

UNION ALL
SELECT 'order_reviews', COUNT(*)
FROM silver.order_reviews;
GO


--------------------------------------------------2. NULL business key validation---------------------------------------------------
USE olist_dwh;
GO

-- 1. Customers
SELECT 'customers' AS table_name, COUNT(*) AS null_keys
FROM silver.customers
WHERE customer_id IS NULL;

-- 2. Geolocation
SELECT 'geolocation' AS table_name, COUNT(*) AS null_keys
FROM silver.geolocation
WHERE zip_code_prefix IS NULL;

-- 3. Sellers
SELECT 'sellers' AS table_name, COUNT(*) AS null_keys
FROM silver.sellers
WHERE seller_id IS NULL;

-- 4. Product category translation
SELECT 'product_category_translation' AS table_name, COUNT(*) AS null_keys
FROM silver.product_category_translation
WHERE category_name_pt IS NULL;

-- 5. Products
SELECT 'products' AS table_name, COUNT(*) AS null_keys
FROM silver.products
WHERE product_id IS NULL;

-- 6. Orders
SELECT 'orders' AS table_name, COUNT(*) AS null_keys
FROM silver.orders
WHERE order_id IS NULL;

-- 7. Order items
SELECT 'order_items' AS table_name, COUNT(*) AS null_keys
FROM silver.order_items
WHERE order_id IS NULL
   OR order_item_id IS NULL;

-- 8. Order payments
SELECT 'order_payments' AS table_name, COUNT(*) AS null_keys
FROM silver.order_payments
WHERE order_id IS NULL
   OR payment_sequential IS NULL;

-- 9. Order reviews
SELECT 'order_reviews' AS table_name, COUNT(*) AS null_keys
FROM silver.order_reviews
WHERE review_id IS NULL;
GO

---------------------------------------------------3. Duplicate business key validation-------------------------------------------------

-- Customers
SELECT 'customers' AS table_name, COUNT(*) AS duplicate_groups
FROM (
    SELECT customer_id
    FROM silver.customers
    GROUP BY customer_id
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Geolocation
SELECT 'geolocation', COUNT(*)
FROM (
    SELECT zip_code_prefix
    FROM silver.geolocation
    GROUP BY zip_code_prefix
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Sellers
SELECT 'sellers', COUNT(*)
FROM (
    SELECT seller_id
    FROM silver.sellers
    GROUP BY seller_id
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Category translation
SELECT 'product_category_translation', COUNT(*)
FROM (
    SELECT category_name_pt
    FROM silver.product_category_translation
    GROUP BY category_name_pt
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Products
SELECT 'products', COUNT(*)
FROM (
    SELECT product_id
    FROM silver.products
    GROUP BY product_id
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Orders
SELECT 'orders', COUNT(*)
FROM (
    SELECT order_id
    FROM silver.orders
    GROUP BY order_id
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Order items
SELECT 'order_items', COUNT(*)
FROM (
    SELECT order_id, order_item_id
    FROM silver.order_items
    GROUP BY order_id, order_item_id
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Payments
SELECT 'order_payments', COUNT(*)
FROM (
    SELECT order_id, payment_sequential
    FROM silver.order_payments
    GROUP BY order_id, payment_sequential
    HAVING COUNT(*) > 1
) d

UNION ALL

-- Reviews
SELECT 'order_reviews', COUNT(*)
FROM (
    SELECT review_id
    FROM silver.order_reviews
    GROUP BY review_id
    HAVING COUNT(*) > 1
) d;
GO



-----------------------------------------------------------4. Referential integrity validation--------------------------------------

SELECT 'Reviews -> Orders' AS relationship, COUNT(*) AS unmatched_rows
FROM silver.order_reviews r
LEFT JOIN silver.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL

UNION ALL

SELECT 'Order Items -> Orders', COUNT(*)
FROM silver.order_items i
LEFT JOIN silver.orders o
    ON i.order_id = o.order_id
WHERE o.order_id IS NULL

UNION ALL

SELECT 'Order Items -> Products', COUNT(*)
FROM silver.order_items i
LEFT JOIN silver.products p
    ON i.product_id = p.product_id
WHERE p.product_id IS NULL

UNION ALL

SELECT 'Order Items -> Sellers', COUNT(*)
FROM silver.order_items i
LEFT JOIN silver.sellers s
    ON i.seller_id = s.seller_id
WHERE s.seller_id IS NULL

UNION ALL

SELECT 'Payments -> Orders', COUNT(*)
FROM silver.order_payments p
LEFT JOIN silver.orders o
    ON p.order_id = o.order_id
WHERE o.order_id IS NULL;
GO

---------------------------------------------------------------------5. Order ID formatting validation---------------------------------

SELECT 'orders' AS table_name, COUNT(*) AS invalid_order_ids
FROM silver.orders
WHERE LEN(order_id) <> 32
   OR order_id LIKE '%"%'

UNION ALL

SELECT 'order_items', COUNT(*)
FROM silver.order_items
WHERE LEN(order_id) <> 32
   OR order_id LIKE '%"%'

UNION ALL

SELECT 'order_payments', COUNT(*)
FROM silver.order_payments
WHERE LEN(order_id) <> 32
   OR order_id LIKE '%"%'

UNION ALL

SELECT 'order_reviews', COUNT(*)
FROM silver.order_reviews
WHERE LEN(order_id) <> 32
   OR order_id LIKE '%"%';
GO

-------------------------------------------------6. Geolocation ZIP code validation--------------------------------------------------

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT zip_code_prefix) AS unique_zip_prefixes,
    SUM(CASE
            WHEN LEN(zip_code_prefix) <> 5 THEN 1
            ELSE 0
        END) AS invalid_zip_lengths
FROM silver.geolocation;
GO

-----------------------------------------------7. Review score validation------------------------------------------------------------

SELECT COUNT(*) AS invalid_review_scores
FROM silver.order_reviews
WHERE review_score NOT BETWEEN 1 AND 5
   OR review_score IS NULL;
GO


--------------------------------------------------8. Customer business key validation------------------------------------------------

SELECT
    COUNT(*) AS total_customer_records,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    COUNT(DISTINCT customer_unique_id) AS unique_customer_unique_ids,
    SUM(CASE
            WHEN customer_unique_id IS NULL THEN 1
            ELSE 0
        END) AS null_customer_unique_ids
FROM silver.customers;
GO
