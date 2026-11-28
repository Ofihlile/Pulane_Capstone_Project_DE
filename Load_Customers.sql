USE OList_Stg;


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