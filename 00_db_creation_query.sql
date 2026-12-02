---Create a staging db
IF NOT EXISTS (
	SELECT 1
	FROM sys.databases
	WHERE name = 'OList_Stg'

)

BEGIN
    CREATE DATABASE OList_Stg;
END;
GO

---Creating a dwh db
IF NOT EXISTS (
    	SELECT 1
    FROM sys.databases
    WHERE name = 'OList_dwh'


)
BEGIN
	CREATE DATABASE OList_dwh;
END;
GO	

---Altering the staging DB to align with medallion architecture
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

