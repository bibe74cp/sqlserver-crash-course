/*
================================================================================
Demo 11: Optional Parameter Optimization (OPO)
================================================================================
*/

USE master;
GO

ALTER DATABASE PerformanceDemo SET COMPATIBILITY_LEVEL = 170;
GO

ALTER DATABASE PerformanceDemo
SET QUERY_STORE = ON
    (
        OPERATION_MODE = READ_WRITE,
        QUERY_CAPTURE_MODE = ALL,
        INTERVAL_LENGTH_MINUTES = 1
    );
GO

USE PerformanceDemo;
GO

-- ============================================================================
-- Setup: Create tables for parameter sniffing demonstration
-- ============================================================================

IF OBJECT_ID('dbo.OrdersForSniffing', 'U') IS NOT NULL
    DROP TABLE dbo.OrdersForSniffing;
GO

CREATE TABLE dbo.OrdersForSniffing (
    OrderID INT NOT NULL PRIMARY KEY,
    CustomerID INT NOT NULL,
    OrderDate DATETIME NOT NULL,
    Amount DECIMAL(10, 2) NOT NULL,
    Status VARCHAR(20) NOT NULL,
    Region VARCHAR(50) NOT NULL
);
GO

-- Insert data with SKEWED distribution
-- Most orders are 'Completed' (45,000)
-- Few orders are 'Pending' (1,000)
-- Very few are 'Cancelled' (100)

-- Completed orders (45,000)
WITH Numbers
AS (
    SELECT ROW_NUMBER() OVER (ORDER BY v1.value, v2.value) AS number
    FROM GENERATE_SERIES(1, 150) v1
    CROSS APPLY GENERATE_SERIES(1, 300) v2
)
INSERT INTO dbo.OrdersForSniffing (OrderID, CustomerID, OrderDate, Amount, Status, Region)
SELECT 
    number,
    (number % 5000) + 1,
    DATEADD(DAY, -(number % 730), GETDATE()),
    (number % 1000) + 100.00,
    'Completed',
    CASE (number % 4)
        WHEN 0 THEN 'North'
        WHEN 1 THEN 'South'
        WHEN 2 THEN 'East'
        ELSE 'West'
    END
FROM Numbers;
GO

-- Pending orders (1,000)
INSERT INTO dbo.OrdersForSniffing (OrderID, CustomerID, OrderDate, Amount, Status, Region)
SELECT 
    50000 + value,
    (value % 5000) + 1,
    DATEADD(DAY, -(value % 30), GETDATE()),
    (value % 500) + 50.00,
    'Pending',
    CASE (value % 4)
        WHEN 0 THEN 'North'
        WHEN 1 THEN 'South'
        WHEN 2 THEN 'East'
        ELSE 'West'
    END
FROM GENERATE_SERIES(1, 1000);
GO

-- Cancelled orders (100)
INSERT INTO dbo.OrdersForSniffing (OrderID, CustomerID, OrderDate, Amount, Status, Region)
SELECT 
    60000 + value,
    (value % 5000) + 1,
    DATEADD(DAY, -(value % 365), GETDATE()),
    (value % 200) + 25.00,
    'Cancelled',
    CASE (value % 4)
        WHEN 0 THEN 'North'
        WHEN 1 THEN 'South'
        WHEN 2 THEN 'East'
        ELSE 'West'
    END
FROM GENERATE_SERIES(1, 100);
GO

-- Create indexes
CREATE NONCLUSTERED INDEX IX_Orders_Status 
    ON dbo.OrdersForSniffing(Status) 
    INCLUDE (OrderDate, Amount);

CREATE NONCLUSTERED INDEX IX_Orders_Region 
    ON dbo.OrdersForSniffing(Region) 
    INCLUDE (OrderDate, Amount);
GO

-- Update statistics
UPDATE STATISTICS dbo.OrdersForSniffing WITH FULLSCAN, NORECOMPUTE;
GO

-- Verify data distribution
SELECT Status, COUNT(*) AS OrderCount
FROM dbo.OrdersForSniffing
GROUP BY Status
ORDER BY OrderCount DESC;
GO

-- ============================================================================
-- 0. STORED PROCEDURE WITH OPTIONAL PARAMETER(S)
-- ============================================================================

CREATE OR ALTER PROCEDURE dbo.GetOrdersByStatus_OPO (
    @Status VARCHAR(20)
)
AS
BEGIN

    SET NOCOUNT ON;
    
    SELECT OrderID, CustomerID, OrderDate, Amount, Status
    FROM dbo.OrdersForSniffing
    WHERE Status = @Status
        OR @Status IS NULL;

END;
GO

-- Disable OPO
ALTER DATABASE SCOPED CONFIGURATION SET OPTIONAL_PARAMETER_OPTIMIZATION = OFF;
GO

ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

DBCC FREEPROCCACHE;  -- Clear plan cache
GO

SET STATISTICS IO, TIME ON;
GO

EXEC dbo.GetOrdersByStatus_OPO @Status = 'Cancelled';
EXEC dbo.GetOrdersByStatus_OPO @Status = NULL;
GO

SET STATISTICS IO, TIME OFF;
GO

-- Enable OPO
ALTER DATABASE SCOPED CONFIGURATION SET OPTIONAL_PARAMETER_OPTIMIZATION = ON;
GO

ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

DBCC FREEPROCCACHE;  -- Clear plan cache
GO

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

EXEC dbo.GetOrdersByStatus_OPO @Status = NULL;
EXEC dbo.GetOrdersByStatus_OPO @Status = 'Cancelled';
GO

SET STATISTICS TIME OFF;
SET STATISTICS IO OFF;
GO

-- ============================================================================
-- CLEANUP (Optional)
-- ============================================================================
/*
DROP PROCEDURE IF EXISTS dbo.GetOrdersByStatus_OPO;
DROP TABLE IF EXISTS dbo.OrdersForSniffing;
GO
*/
