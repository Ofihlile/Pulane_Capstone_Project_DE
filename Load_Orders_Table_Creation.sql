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
        	order_purchase_timestamp DATETIME,
        	order_approved_at DATETIME,
        	order_delivered_carrier_date DATETIME,
        	order_delivered_customer_date DATETIME,
        	order_estimated_delivery_date DATETIME
    
);

END;
GO