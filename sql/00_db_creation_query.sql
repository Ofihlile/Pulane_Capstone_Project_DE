---Create a staging db
IF NOT EXISTS (
	SELECT 1
	FROM sys.databases
	WHERE name = 'olist_Stg'

)

BEGIN
    CREATE DATABASE olist_Stg;
END;
GO

---Creating a dwh db
IF NOT EXISTS (
    	SELECT 1
    FROM sys.databases
    WHERE name = 'olist_dwh'


)
BEGIN
	CREATE DATABASE olist_dwh;
END;
GO	