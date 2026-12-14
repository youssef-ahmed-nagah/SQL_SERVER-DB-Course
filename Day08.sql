/*
  Day 8 - Indexes, system DBs, temp tables, ROLLUP / CUBE / GROUPING SETS,
          PIVOT / UNPIVOT, Views, MERGE
  uses CompanyDB
*/
USE CompanyDB;
GO

--------------------------------------------------------------
-- Indexes
--------------------------------------------------------------
-- table without PK = heap (no order, table scan)
CREATE TABLE Visitors
(
    Id        INT,
    Name      VARCHAR(30),
    Phone     VARCHAR(15),
    VisitDate DATE
);

INSERT INTO Visitors VALUES
(3, 'Hamada', '0100', '2024-01-05'), (1, 'Soha', '0111', '2024-01-02'),
(2, 'Omar',   '0122', '2024-01-03'), (5, 'Omar', '0155', '2024-01-09'),
(4, 'Laila',  '0106', '2024-01-07');

SELECT * FROM Visitors;     -- comes in insert order

-- one clustered index per table -> data sorted physically by Id
CREATE CLUSTERED INDEX IX_Visitors_Id ON Visitors(Id);
SELECT * FROM Visitors;     -- now sorted by Id

-- second clustered gives an error
-- CREATE CLUSTERED INDEX IX_Visitors_Name ON Visitors(Name);

-- many nonclustered allowed
CREATE NONCLUSTERED INDEX IX_Visitors_Name ON Visitors(Name);
CREATE NONCLUSTERED INDEX IX_Visitors_Date ON Visitors(VisitDate);
CREATE UNIQUE NONCLUSTERED INDEX IX_Visitors_Phone ON Visitors(Phone);

-- INSERT INTO Visitors VALUES (6, 'Test', '0100', GETDATE());   -- duplicate phone -> error

-- Employees already has a clustered index from the PK (SSN)
CREATE NONCLUSTERED INDEX IX_Emp_Fname ON Employees(Fname);
CREATE NONCLUSTERED INDEX IX_Emp_Dno   ON Employees(Dno) INCLUDE (Salary);

SELECT * FROM Employees WHERE Fname = 'Omar';   -- can use IX_Emp_Fname

-- list indexes
SELECT t.name AS TableName, i.name AS IndexName, i.type_desc, i.is_unique
FROM sys.indexes i JOIN sys.tables t ON i.object_id = t.object_id
WHERE t.name IN ('Visitors', 'Employees');

-- PK -> clustered, UNIQUE -> nonclustered automatically
CREATE TABLE Std_Index_Test
(
    Id   INT PRIMARY KEY,
    Name VARCHAR(30),
    Nid  CHAR(14) UNIQUE
);
EXEC sp_helpindex 'Std_Index_Test';

DROP INDEX IX_Visitors_Date ON Visitors;
DROP TABLE Std_Index_Test;
GO

--------------------------------------------------------------
-- system databases
--------------------------------------------------------------
SELECT name, database_id, create_date FROM sys.databases;   -- master, tempdb, model, msdb + mine

--------------------------------------------------------------
-- temp tables (stored in tempdb)
--------------------------------------------------------------
-- local: this session only
CREATE TABLE #DeptSummary (Dno INT, EmpCount INT, TotalSalary INT);
INSERT INTO #DeptSummary
SELECT Dno, COUNT(*), SUM(Salary) FROM Employees WHERE Dno IS NOT NULL GROUP BY Dno;
SELECT * FROM #DeptSummary;

-- global: any session can see it until all sessions using it close
CREATE TABLE ##SharedNotes (Id INT, Note VARCHAR(50));
INSERT INTO ##SharedNotes VALUES (1, 'open a new query window and select me');
SELECT * FROM ##SharedNotes;

DROP TABLE #DeptSummary;
DROP TABLE ##SharedNotes;
GO

--------------------------------------------------------------
-- ROLLUP / CUBE / GROUPING SETS
--------------------------------------------------------------
-- total per gender + grand total
SELECT Gender, SUM(Salary) AS TotalSalary
FROM Employees
GROUP BY ROLLUP(Gender);

-- per dept and gender, subtotal per dept, grand total
SELECT Dno, Gender, SUM(Salary) AS TotalSalary
FROM Employees
WHERE Dno IS NOT NULL
GROUP BY ROLLUP(Dno, Gender);

-- same with labels instead of NULL
SELECT CASE WHEN GROUPING(Dno) = 1 THEN 'All depts' ELSE CAST(Dno AS VARCHAR(10)) END AS Dept,
       CASE WHEN GROUPING(Gender) = 1 THEN 'All' ELSE Gender END AS Gender,
       SUM(Salary) AS TotalSalary
FROM Employees
WHERE Dno IS NOT NULL
GROUP BY ROLLUP(Dno, Gender);

-- all combinations (also total per gender alone)
SELECT Dno, Gender, SUM(Salary) AS TotalSalary
FROM Employees
WHERE Dno IS NOT NULL
GROUP BY CUBE(Dno, Gender);

-- only the groupings I choose, no grand total
SELECT Dno, Gender, SUM(Salary) AS TotalSalary
FROM Employees
WHERE Dno IS NOT NULL
GROUP BY GROUPING SETS ((Dno), (Gender));
GO

--------------------------------------------------------------
-- PIVOT / UNPIVOT
--------------------------------------------------------------
CREATE TABLE SalesData
(
    Salesman VARCHAR(20),
    Product  VARCHAR(20),
    Quantity INT
);

INSERT INTO SalesData VALUES
('Ahmed', 'Laptop', 10), ('Ahmed', 'Mouse', 50), ('Ahmed', 'Laptop', 5),
('Ali',   'Laptop', 7),  ('Ali',   'Screen', 12), ('Mona', 'Mouse', 30),
('Mona',  'Screen', 8),  ('Mona',  'Laptop', 3);

-- salesmen become columns
SELECT * FROM
(SELECT Salesman, Product, Quantity FROM SalesData) AS src
PIVOT (SUM(Quantity) FOR Salesman IN ([Ahmed], [Ali], [Mona])) AS pvt;

-- products become columns
SELECT * FROM
(SELECT Salesman, Product, Quantity FROM SalesData) AS src
PIVOT (SUM(Quantity) FOR Product IN ([Laptop], [Mouse], [Screen])) AS pvt;

-- save the pivot then reverse it
SELECT * INTO SalesPivot FROM
(SELECT Salesman, Product, Quantity FROM SalesData) AS src
PIVOT (SUM(Quantity) FOR Salesman IN ([Ahmed], [Ali], [Mona])) AS pvt;

SELECT Product, Salesman, Quantity
FROM SalesPivot
UNPIVOT (Quantity FOR Salesman IN ([Ahmed], [Ali], [Mona])) AS unpvt;

DROP TABLE SalesPivot;
GO

--------------------------------------------------------------
-- Views
--------------------------------------------------------------
CREATE VIEW VEmployees
AS
SELECT SSN, Fname, Lname, Gender, Address, Dno FROM Employees;     -- no salary (hidden)
GO

SELECT * FROM VEmployees;
SELECT Fname FROM VEmployees WHERE Dno = 10;
GO

-- filter view: employees living in Cairo
CREATE VIEW VCairo
AS
SELECT SSN, Fname, Lname, Address FROM Employees WHERE Address = 'Cairo';
GO

-- male employees with my own column names
CREATE VIEW VMale (Id, FirstName, LastName, Sal, Dept)
AS
SELECT SSN, Fname, Lname, Salary, Dno FROM Employees WHERE Gender = 'M';
GO

SELECT FirstName, Sal FROM VMale;
GO

-- view on views
CREATE VIEW VCairoMale
AS
SELECT c.Fname, c.Lname FROM VCairo c
WHERE c.SSN IN (SELECT Id FROM VMale);
GO

-- join view (hides the joins from whoever uses it)
CREATE VIEW VEmpDetails
AS
SELECT e.SSN, e.Fname + ' ' + e.Lname AS EmpName, d.Dname, p.Pname, w.Hours
FROM Employees e
JOIN Departments d ON e.Dno = d.Dnum
JOIN Works_On w    ON e.SSN = w.ESSN
JOIN Projects p    ON p.Pnumber = w.Pno;
GO

SELECT * FROM VEmpDetails WHERE Dname = 'Sales';
SELECT Dname, SUM(Hours) AS TotalHours FROM VEmpDetails GROUP BY Dname;
GO

-- encrypted view: sp_helptext can't show the code
CREATE VIEW VSalaries
WITH ENCRYPTION
AS
SELECT Fname, Salary FROM Employees WHERE Salary > 3000;
GO

EXEC sp_helptext 'VCairo';       -- shows code
EXEC sp_helptext 'VSalaries';    -- "text is encrypted"
GO

-- DML through a view (one table only)
-- columns not in the view must allow NULL / have default / identity / computed
CREATE VIEW VDept30
AS
SELECT SSN, Fname, Lname, Gender, Salary, Dno FROM Employees WHERE Dno = 30
WITH CHECK OPTION;              -- can't insert / move a row outside dept 30
GO

INSERT INTO VDept30 VALUES (777001, 'Hesham', 'Ragab', 'M', 2000, 30);
SELECT * FROM VDept30;

-- these fail because of CHECK OPTION
-- INSERT INTO VDept30 VALUES (777002, 'Test', 'Test', 'M', 2000, 10);
-- UPDATE VDept30 SET Dno = 10 WHERE SSN = 777001;

UPDATE VDept30 SET Salary = 2100 WHERE SSN = 777001;
DELETE FROM VDept30 WHERE SSN = 777001;

-- multi-table view: can't change columns from two tables in one statement
-- UPDATE VEmpDetails SET EmpName = 'x', Dname = 'y' WHERE SSN = 112233;   -- error
GO

-- indexed view: SCHEMABINDING + dbo. + COUNT_BIG + unique clustered index
CREATE VIEW dbo.VDeptSalary
WITH SCHEMABINDING
AS
SELECT Dno, COUNT_BIG(*) AS EmpCount, SUM(ISNULL(Salary, 0)) AS TotalSalary
FROM dbo.Employees
WHERE Dno IS NOT NULL
GROUP BY Dno;
GO

CREATE UNIQUE CLUSTERED INDEX IX_VDeptSalary ON dbo.VDeptSalary(Dno);
GO

SELECT * FROM dbo.VDeptSalary;
-- ALTER TABLE Employees DROP COLUMN Salary;   -- blocked because of schemabinding
GO

-- partitioned view idea (UNION ALL of same structure tables, could be on other servers)
CREATE TABLE Visitors_2023 (Id INT, Name VARCHAR(30), VisitYear INT CHECK (VisitYear = 2023));
CREATE TABLE Visitors_2024 (Id INT, Name VARCHAR(30), VisitYear INT CHECK (VisitYear = 2024));
INSERT INTO Visitors_2023 VALUES (1, 'Adham', 2023), (2, 'Reem', 2023);
INSERT INTO Visitors_2024 VALUES (1, 'Salah', 2024);
GO

CREATE VIEW VAllVisitors
AS
SELECT Id, Name, VisitYear FROM Visitors_2023
UNION ALL
SELECT Id, Name, VisitYear FROM Visitors_2024;
GO

SELECT * FROM VAllVisitors;
SELECT * FROM VAllVisitors WHERE VisitYear = 2024;
GO

--------------------------------------------------------------
-- MERGE
--------------------------------------------------------------
CREATE TABLE LastTransaction  (Id INT PRIMARY KEY, Name VARCHAR(20), Salary INT);
CREATE TABLE DailyTransaction (Id INT PRIMARY KEY, Name VARCHAR(20), Salary INT);

INSERT INTO LastTransaction  VALUES (1, 'ahmed', 1000), (2, 'omar', 2000), (4, 'mona', 3000);
INSERT INTO DailyTransaction VALUES (1, 'ahmed', 1000), (2, 'omar', 2100), (10, 'sayed', 5000);
GO

-- 1) update matched, insert new
BEGIN TRAN;
    MERGE INTO LastTransaction AS T
    USING DailyTransaction AS S
    ON T.Id = S.Id
    WHEN MATCHED THEN
        UPDATE SET T.Salary = S.Salary
    WHEN NOT MATCHED THEN
        INSERT (Id, Name, Salary) VALUES (S.Id, S.Name, S.Salary);

    SELECT * FROM LastTransaction;
ROLLBACK;

-- 2) update only if the new salary is bigger, and show what happened
BEGIN TRAN;
    MERGE INTO LastTransaction AS T
    USING (SELECT Id, Name, Salary FROM DailyTransaction) AS S
    ON T.Id = S.Id
    WHEN MATCHED AND S.Salary > T.Salary THEN
        UPDATE SET T.Salary = S.Salary
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (Id, Name, Salary) VALUES (S.Id, S.Name, S.Salary)
    OUTPUT $action AS Action1, inserted.Id, deleted.Salary AS OldSalary, inserted.Salary AS NewSalary;
ROLLBACK;

-- 3) full sync: rows not in the daily table get deleted
-- (BY SOURCE accepts UPDATE or DELETE only, not INSERT)
BEGIN TRAN;
    MERGE INTO LastTransaction AS T
    USING DailyTransaction AS S
    ON T.Id = S.Id
    WHEN MATCHED THEN
        UPDATE SET T.Salary = S.Salary
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (Id, Name, Salary) VALUES (S.Id, S.Name, S.Salary)
    WHEN NOT MATCHED BY SOURCE THEN
        DELETE;

    SELECT * FROM LastTransaction;      -- mona removed
ROLLBACK;

SELECT * FROM LastTransaction;          -- original data
