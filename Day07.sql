/*
  Day 7 - Variables, dynamic SQL, IF / WHILE / TRY CATCH, batch & transaction,
          built in functions, user defined functions
  uses CompanyDB
*/
USE CompanyDB;
GO

--------------------------------------------------------------
-- local variables (select the whole batch and run it together)
--------------------------------------------------------------
DECLARE @x INT;              -- NULL by default
SET @x = 10;
SELECT @x = 100;
SELECT @x AS x;

DECLARE @avg INT;
SELECT @avg = AVG(Salary) FROM Employees;
SELECT @avg AS AvgSalary;

-- no rows -> variable keeps its old value
DECLARE @sal INT = 100;
SELECT @sal = Salary FROM Employees WHERE SSN = 999999;
SELECT @sal AS StillOld;

-- many rows -> takes the last one
SELECT @sal = Salary FROM Employees WHERE Dno = 10;
SELECT @sal AS LastValue;

-- more than one variable
DECLARE @name VARCHAR(20), @dno INT;
SELECT @name = Fname, @dno = Dno FROM Employees WHERE SSN = 112233;
SELECT @name AS Name, @dno AS Dept;

-- assign inside update (gets the old salary of that row)
DECLARE @oldSal INT;
BEGIN TRAN;
    UPDATE Employees SET Salary = Salary + 500, @oldSal = Salary WHERE SSN = 112244;
    SELECT @oldSal AS OldSalary, Salary AS NewSalary FROM Employees WHERE SSN = 112244;
ROLLBACK;

-- table variable
DECLARE @HighPaid TABLE (SSN INT, Fname VARCHAR(20), Salary INT);
INSERT INTO @HighPaid
SELECT SSN, Fname, Salary FROM Employees WHERE Salary > 2000;
SELECT * FROM @HighPaid;

-- variable with TOP
DECLARE @n INT = 4;
SELECT TOP (@n) Fname, Salary FROM Employees ORDER BY Salary DESC;
GO

--------------------------------------------------------------
-- dynamic SQL
--------------------------------------------------------------
DECLARE @col VARCHAR(30) = 'Fname', @tab VARCHAR(30) = 'Employees';
EXEC ('SELECT ' + @col + ' FROM ' + @tab);

-- unsafe: input goes inside the string
DECLARE @input VARCHAR(50) = '112233 OR 1=1';
EXEC ('SELECT Fname FROM Employees WHERE SSN = ' + @input);     -- returns everybody!

-- safe: parameter with sp_executesql
DECLARE @id INT = 112233;
EXEC sp_executesql N'SELECT Fname FROM Employees WHERE SSN = @ssn', N'@ssn INT', @ssn = @id;
GO

--------------------------------------------------------------
-- global variables
--------------------------------------------------------------
SELECT @@SERVERNAME AS ServerName, @@VERSION AS Version;

UPDATE Employees SET Salary = Salary WHERE Dno = 10;
SELECT @@ROWCOUNT AS RowsAffected;

CREATE TABLE Ident_Test (Id INT IDENTITY(100, 5), Name VARCHAR(20));
INSERT INTO Ident_Test VALUES ('first'), ('second');
SELECT @@IDENTITY AS LastIdentity;      -- 105

DECLARE @v VARCHAR(300) = @@VERSION;
SELECT @v;

DROP TABLE Ident_Test;
GO

--------------------------------------------------------------
-- IF / ELSE, BEGIN END
--------------------------------------------------------------
DECLARE @rows INT;
BEGIN TRAN;
    UPDATE Employees SET Salary += 100 WHERE Dno = 40;
    SET @rows = @@ROWCOUNT;
ROLLBACK;

IF @rows > 0
BEGIN
    SELECT 'there are affected rows';
    SELECT @rows AS RowsCount;
END
ELSE
    SELECT 'no rows affected';       -- dept 40 has no employees

-- IF EXISTS
IF EXISTS (SELECT name FROM sys.tables WHERE name = 'Bonus')
    SELECT 'table already exists';
ELSE
    CREATE TABLE Bonus (SSN INT, Amount INT);

-- delete the dept only if it has no employees
IF NOT EXISTS (SELECT 1 FROM Employees WHERE Dno = 20)
    DELETE FROM Departments WHERE Dnum = 20;
ELSE
    SELECT 'dept 20 has employees, can not delete';
GO

--------------------------------------------------------------
-- TRY ... CATCH
--------------------------------------------------------------
BEGIN TRY
    DELETE FROM Departments WHERE Dnum = 10;     -- FK error
END TRY
BEGIN CATCH
    SELECT 'dept 10 has relations' AS Msg,
           ERROR_NUMBER()  AS ErrNumber,
           ERROR_LINE()    AS ErrLine,
           ERROR_MESSAGE() AS ErrMessage;
END CATCH;

-- @@ERROR (0 means ok)
UPDATE Employees SET Salary = Salary / 0 WHERE SSN = 112233;
SELECT @@ERROR AS ErrorCode;      -- 8134 divide by zero
GO

--------------------------------------------------------------
-- WHILE + CONTINUE / BREAK
--------------------------------------------------------------
DECLARE @i INT = 10;
WHILE @i <= 20
BEGIN
    SET @i += 1;
    IF @i = 14 CONTINUE;
    IF @i = 17 BREAK;
    PRINT @i;
END

-- fill a table with a loop
DECLARE @k INT = 1;
WHILE @k <= 5
BEGIN
    INSERT INTO Bonus VALUES (112233, @k * 100);
    SET @k += 1;
END
SELECT * FROM Bonus;
DROP TABLE Bonus;
GO

--------------------------------------------------------------
-- CHOOSE, IIF, WAITFOR
--------------------------------------------------------------
SELECT CHOOSE(2, 'Omar', 'Nasr', 'Ali') AS Name;       -- Nasr
SELECT Fname, CHOOSE(Dno / 10, 'Development', 'HR', 'Sales', 'Research') AS DeptName
FROM Employees;
SELECT Fname, IIF(Gender = 'M', 'Mr. ', 'Ms. ') + Fname AS Title FROM Employees;

WAITFOR DELAY '00:00:02';
SELECT 'after 2 seconds';
GO

--------------------------------------------------------------
-- batch / GO / transaction
--------------------------------------------------------------
CREATE TABLE Parent (PID INT PRIMARY KEY);
CREATE TABLE Child  (CID INT REFERENCES Parent(PID));
GO
INSERT INTO Parent VALUES (1), (2), (3), (4);

-- explicit transaction + rollback -> nothing saved
BEGIN TRANSACTION;
    INSERT INTO Child VALUES (1);
    INSERT INTO Child VALUES (2);
ROLLBACK;
SELECT * FROM Child;      -- empty

-- all or nothing: 6 is not in Parent so the whole thing is rolled back
BEGIN TRY
    BEGIN TRANSACTION;
        INSERT INTO Child VALUES (1);
        INSERT INTO Child VALUES (6);
        INSERT INTO Child VALUES (2);
    COMMIT;
END TRY
BEGIN CATCH
    ROLLBACK;
    SELECT ERROR_MESSAGE() AS ErrorMessage;
END CATCH;

SELECT * FROM Child;      -- still empty

DROP TABLE Child;
DROP TABLE Parent;
GO

--------------------------------------------------------------
-- built in functions
--------------------------------------------------------------
-- null
SELECT Fname, ISNULL(Salary, 0) AS Salary, NULLIF(Dno, 10) AS DnoNot10 FROM Employees;
SELECT Fname, COALESCE(Salary, SuperSSN, 0) AS FirstNotNull FROM Employees;

-- string
SELECT UPPER(Fname) AS Upper1, LOWER(Lname) AS Lower1, LEN(Fname) AS Len1,
       SUBSTRING(Lname, 1, 3) AS Sub1, LEFT(Fname, 1) + '.' + Lname AS Short,
       REPLACE(Address, 'Alex', 'Alexandria') AS City, REVERSE(Fname) AS Rev
FROM Employees;

-- conversion
SELECT Fname, CAST(Salary AS DECIMAL(10, 2)) AS Sal, CONVERT(VARCHAR(20), BirthDate, 103) AS Birth
FROM Employees;

-- date
SELECT Fname, YEAR(BirthDate) AS Y, MONTH(BirthDate) AS M, DAY(BirthDate) AS D,
       DATEDIFF(YEAR, BirthDate, GETDATE()) AS Age,
       DATEADD(YEAR, 60, BirthDate) AS RetireDate
FROM Employees;

-- math
SELECT Fname, Salary, POWER(Salary, 2) AS Sq, SQRT(Salary) AS Root, ROUND(Salary / 7.0, 2) AS Rnd
FROM Employees WHERE Salary IS NOT NULL;

-- longest first name
DECLARE @maxLen INT;
SELECT @maxLen = MAX(LEN(Fname)) FROM Employees;
SELECT Fname FROM Employees WHERE LEN(Fname) = @maxLen;

SELECT TOP (1) WITH TIES Fname FROM Employees ORDER BY LEN(Fname) DESC;
GO

--------------------------------------------------------------
-- window functions LAG / LEAD / FIRST_VALUE / LAST_VALUE
--------------------------------------------------------------
SELECT Fname, Salary,
       LAG(Salary)  OVER (ORDER BY Salary) AS PrevSalary,
       LEAD(Salary) OVER (ORDER BY Salary) AS NextSalary,
       LAG(Fname)   OVER (ORDER BY Salary) AS PrevName,
       LEAD(Fname)  OVER (ORDER BY Salary) AS NextName
FROM Employees
WHERE Salary IS NOT NULL;

-- diff between me and the one before me in the same dept
SELECT Fname, Dno, Salary,
       Salary - LAG(Salary) OVER (PARTITION BY Dno ORDER BY Salary) AS DiffFromPrev
FROM Employees
WHERE Dno IS NOT NULL;

SELECT Fname, Dno, Salary,
       FIRST_VALUE(Fname) OVER (PARTITION BY Dno ORDER BY Salary) AS LowestInDept,
       LAST_VALUE(Fname)  OVER (PARTITION BY Dno ORDER BY Salary
                                ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS HighestInDept
FROM Employees
WHERE Dno IS NOT NULL;

-- prev / next for one employee only (filter after calculating)
SELECT * FROM
(
    SELECT Fname, Salary,
           LAG(Fname)  OVER (ORDER BY Salary) AS PrevName,
           LEAD(Fname) OVER (ORDER BY Salary) AS NextName
    FROM Employees
) AS t
WHERE Fname = 'Amr';
GO

--------------------------------------------------------------
-- User defined functions
--------------------------------------------------------------

-- 1) scalar
CREATE FUNCTION dbo.GetEmpName (@ssn INT)
RETURNS VARCHAR(41)
AS
BEGIN
    DECLARE @name VARCHAR(41);
    SELECT @name = Fname + ' ' + Lname FROM Employees WHERE SSN = @ssn;
    RETURN @name;
END
GO

SELECT dbo.GetEmpName(112233) AS EmpName;    -- needs dbo.
GO

-- another scalar: age from birth date
CREATE FUNCTION dbo.GetAge (@birth DATE)
RETURNS INT
AS
BEGIN
    RETURN DATEDIFF(YEAR, @birth, GETDATE());
END
GO

SELECT Fname, dbo.GetAge(BirthDate) AS Age FROM Employees;
GO

-- 2) inline table valued (one select only)
CREATE FUNCTION dbo.EmpsInDept (@dno INT)
RETURNS TABLE
AS
RETURN
(
    SELECT SSN, Fname, Lname, Salary * 12 AS AnnualSalary
    FROM Employees
    WHERE Dno = @dno
);
GO

SELECT * FROM dbo.EmpsInDept(10);
SELECT SUM(AnnualSalary) AS Total FROM dbo.EmpsInDept(30);
SELECT e.Fname, d.Dname
FROM dbo.EmpsInDept(20) e CROSS JOIN Departments d WHERE d.Dnum = 20;
GO

-- 3) multi statement table valued (can use IF)
CREATE FUNCTION dbo.GetEmployees (@format VARCHAR(10))
RETURNS @t TABLE (SSN INT, EmpName VARCHAR(41))
AS
BEGIN
    IF @format = 'first'
        INSERT INTO @t SELECT SSN, Fname FROM Employees;
    ELSE IF @format = 'last'
        INSERT INTO @t SELECT SSN, Lname FROM Employees;
    ELSE IF @format = 'full'
        INSERT INTO @t SELECT SSN, Fname + ' ' + ISNULL(Lname, '') FROM Employees;
    RETURN;
END
GO

SELECT * FROM dbo.GetEmployees('first');
SELECT * FROM dbo.GetEmployees('full');
