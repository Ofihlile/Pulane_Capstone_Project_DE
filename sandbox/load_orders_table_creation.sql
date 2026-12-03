USE OList_Stg;

GO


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
GO


---Products table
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
        product_name_lenght INT,
        product_description_lenght INT,
        product_photos_qty INT,
        product_weight_g INT,
        product_length_cm INT,
        product_height_cm INT,
        product_width_cm INT
    );
END

---Order Items table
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
END

---Payments table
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
END

---Reviews table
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
END

---Sellers table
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
END

---Geolocation table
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
END

---Verify Everything Was Created

SELECT name
FROM sys.tables
ORDER BY name;