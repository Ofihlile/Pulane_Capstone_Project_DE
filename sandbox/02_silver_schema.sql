--First check that the silver schema is not created already
SELECT *
    FROM sys.schemas

---Create the silver schema by making sure there are no duplicates
USE olist_dwh;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'silver'
)
EXEC('CREATE SCHEMA silver');
GO