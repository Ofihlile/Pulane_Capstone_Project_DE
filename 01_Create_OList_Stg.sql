USE OList_Stg;

-- Customers
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_customers'
)
BEGIN
    CREATE TABLE dbo.stg_customers
    (
        customer_id VARCHAR(50),
        customer_unique_id VARCHAR(50),
        customer_zip_code_prefix VARCHAR(50),
        customer_city VARCHAR(100),
        customer_state VARCHAR(10)
    );
END;

-- Orders
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_orders'
)
BEGIN
    CREATE TABLE dbo.stg_orders
    (
        order_id VARCHAR(50),
        customer_id VARCHAR(50),
        order_status VARCHAR(50),
        order_purchase_timestamp VARCHAR(50),
        order_approved_at VARCHAR(50),
        order_delivered_carrier_date VARCHAR(50),
        order_delivered_customer_date VARCHAR(50),
        order_estimated_delivery_date VARCHAR(50)
    );
END;

-- Products
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_products'
)
BEGIN
    CREATE TABLE dbo.stg_products
    (
        product_id VARCHAR(50),
    product_category_name VARCHAR(100),
    product_name_lenght VARCHAR(50),
    product_description_lenght VARCHAR(50),
    product_photos_qty VARCHAR(50),
    product_weight_g VARCHAR(50),
    product_length_cm VARCHAR(50),
    product_height_cm VARCHAR(50),
    product_width_cm VARCHAR(50)
    );
END;

-- Order Items
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_order_items'
)
BEGIN
    CREATE TABLE dbo.stg_order_items
    (
        order_id VARCHAR(50),
        order_item_id INT,
        product_id VARCHAR(50),
        seller_id VARCHAR(50),
        shipping_limit_date DATETIME,
        price DECIMAL(18,2),
        freight_value DECIMAL(18,2)
    );
END;

-- Payments
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_payments'
)
BEGIN
    CREATE TABLE dbo.stg_payments
    (
        order_id VARCHAR(50),
        payment_sequential INT,
        payment_type VARCHAR(50),
        payment_installments INT,
        payment_value DECIMAL(18,2)
    );
END;

-- Reviews
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_reviews'
)
BEGIN
    CREATE TABLE dbo.stg_reviews
    (
        review_id VARCHAR(50),
        order_id VARCHAR(50),
        review_score INT,
        review_comment_title VARCHAR(255),
        review_comment_message VARCHAR(MAX),
        review_creation_date DATETIME,
        review_answer_timestamp DATETIME
    );
END;


-- Sellers
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_sellers'
)
BEGIN
    CREATE TABLE dbo.stg_sellers
    (
        seller_id VARCHAR(50),
        seller_zip_code_prefix VARCHAR(20),
        seller_city VARCHAR(100),
        seller_state VARCHAR(10)
    );
END;

-- Geolocation
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_geolocation'
)
BEGIN
    CREATE TABLE dbo.stg_geolocation
    (
        geolocation_zip_code_prefix VARCHAR(20),
        geolocation_lat DECIMAL(18,8),
        geolocation_lng DECIMAL(18,8),
        geolocation_city VARCHAR(100),
        geolocation_state VARCHAR(10)
    );
END;

---Product category translation

IF NOT EXISTS (
    SELECT 1
    FROM sys.tables
    WHERE name = 'stg_product_category_translation'
)
BEGIN
    CREATE TABLE dbo.stg_product_category_name_translation
    (

	product_category_name NVARCHAR(255),
    	product_category_name_english NVARCHAR(255)
    );
END

-- Verify tables
SELECT name
FROM sys.tables
WHERE name LIKE 'stg_%'
ORDER BY name;