USE master;
GO

ALTER DATABASE OLIST_Stg
SET OFFLINE WITH ROLLBACK IMMEDIATE;
GO

ALTER DATABASE OLIST_Stg
SET ONLINE;
GO

ALTER DATABASE OLIST_Stg
MODIFY NAME = olist_stg;
GO

SELECT name
FROM sys.databases
ORDER BY name;

USE olist_stg;
GO

CREATE SCHEMA bronze;
GO

USE olist_stg;

USE olist_stg;
GO

SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s
    ON t.schema_id = s.schema_id
ORDER BY s.name, t.name;
GO

SELECT name
FROM sys.schemas
ORDER BY name;

USE olist_stg;
GO

SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s
    ON t.schema_id = s.schema_id
ORDER BY s.name, t.name;

USE olist_stg;
GO

ALTER SCHEMA bronze TRANSFER dbo.stg_customers;
ALTER SCHEMA bronze TRANSFER dbo.stg_orders;
ALTER SCHEMA bronze TRANSFER dbo.stg_order_items;
ALTER SCHEMA bronze TRANSFER dbo.stg_products;
ALTER SCHEMA bronze TRANSFER dbo.stg_payments;
ALTER SCHEMA bronze TRANSFER dbo.stg_reviews;
ALTER SCHEMA bronze TRANSFER dbo.stg_sellers;
ALTER SCHEMA bronze TRANSFER dbo.stg_geolocation;
ALTER SCHEMA bronze TRANSFER dbo.stg_product_category_translation;
GO

drop table dbo.Customers_Stg
drop table dbo.[dbo.stg_customers]
drop table dbo.stg_product_category_name_translation

EXEC sp_rename 'bronze.stg_customers', 'customers';
EXEC sp_rename 'bronze.stg_orders', 'orders';
EXEC sp_rename 'bronze.stg_order_items', 'order_items';
EXEC sp_rename 'bronze.stg_products', 'products';
EXEC sp_rename 'bronze.stg_payments', 'order_payments';
EXEC sp_rename 'bronze.stg_reviews', 'order_reviews';
EXEC sp_rename 'bronze.stg_sellers', 'sellers';
EXEC sp_rename 'bronze.stg_geolocation', 'geolocation';
EXEC sp_rename 'bronze.stg_product_category_translation', 'product_category_translation';
GO

--Rename the tables after altering
EXEC sp_rename 'bronze.stg_customers', 'customers';
EXEC sp_rename 'bronze.stg_orders', 'orders';
EXEC sp_rename 'bronze.stg_order_items', 'order_items';
EXEC sp_rename 'bronze.stg_products', 'products';
EXEC sp_rename 'bronze.stg_payments', 'order_payments';
EXEC sp_rename 'bronze.stg_reviews', 'order_reviews';
EXEC sp_rename 'bronze.stg_sellers', 'sellers';
EXEC sp_rename 'bronze.stg_geolocation', 'geolocation';
EXEC sp_rename 'bronze.stg_product_category_translation', 'product_category_translation';
GO

---Dropping extra tables created
SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s
    ON t.schema_id = s.schema_id
ORDER BY s.name, t.name;