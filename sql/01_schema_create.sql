
----------------1. bronze schema
--First check that the bronze schema is not created already
SELECT *
    FROM sys.schemas

---Create the bronze schema by making sure there are no duplicates
USE olist_stg;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'bronze'
)
EXEC('CREATE SCHEMA bronze');
GO

----------------2. silver schema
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

----------------3. gold schema

--First check that the gold schema is not created already
SELECT *
    FROM sys.schemas

---Create the gold schema by making sure there are no duplicates
USE olist_dwh;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'gold'
)
EXEC('CREATE SCHEMA gold');
GO