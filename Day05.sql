USE CompanyDB;
GO

--------------------------------------------------------------
-- TOP
--------------------------------------------------------------
SELECT TOP (3) * FROM Employees;
SELECT TOP (3) * FROM Employees WHERE Salary >= 1000;
SELECT TOP (3) Fname, Salary FROM Employees ORDER BY Salary DESC;   -- top 3 salaries

-- WITH TIES needs ORDER BY, brings extra rows equal to the last one
SELECT TOP (2) WITH TIES Fname, Dno FROM Employees ORDER BY Dno DESC;

-- random
SELECT NEWID();
SELECT TOP (3) Fname FROM Employees ORDER BY NEWID();    -- 3 random employees

--------------------------------------------------------------
-- alias can't be used in WHERE (WHERE runs before SELECT)
--------------------------------------------------------------
-- SELECT Fname + ' ' + Lname AS FullName FROM Employees WHERE FullName = 'Amr Abdo';  -- error

SELECT Fname + ' ' + Lname AS FullName FROM Employees WHERE Fname + ' ' + Lname = 'Amr Abdo';

SELECT * FROM (SELECT Fname + ' ' + Lname AS FullName, Salary FROM Employees) AS t
WHERE FullName = 'Amr Abdo';

-- full path  server.database.schema.object
SELECT * FROM CompanyDB.dbo.Employees;
-- SELECT * FROM [MyPC\SQL2022].CompanyDB.dbo.Employees;   -- needs the server name

--------------------------------------------------------------
-- copy tables
--------------------------------------------------------------
SELECT * INTO Emp_Copy FROM Employees;                     -- structure + data
SELECT * INTO Emp_Structure FROM Employees WHERE 1 = 2;    -- structure only
INSERT INTO Emp_Structure SELECT * FROM Employees WHERE Dno = 10;   -- data only

SELECT * FROM Emp_Copy;
SELECT * FROM Emp_Structure;

DROP TABLE Emp_Copy;
DROP TABLE Emp_Structure;

--------------------------------------------------------------
-- HAVING without GROUP BY (whole table is one group)
--------------------------------------------------------------
SELECT SUM(Salary) AS TotalSalary FROM Employees HAVING COUNT(SSN) < 100;
SELECT SUM(Salary) AS TotalSalary FROM Employees HAVING COUNT(SSN) > 100;   -- empty

--------------------------------------------------------------
-- Ranking functions
--------------------------------------------------------------
SELECT Fname, Salary,
       ROW_NUMBER() OVER (ORDER BY Salary DESC) AS RN,
       RANK()       OVER (ORDER BY Salary DESC) AS RK,
       DENSE_RANK() OVER (ORDER BY Salary DESC) AS DR,
       NTILE(4)     OVER (ORDER BY Salary DESC) AS Grp
FROM Employees
WHERE Salary IS NOT NULL;

-- 3rd highest salary (two ways)
SELECT MIN(Salary) AS ThirdMax
FROM (SELECT TOP (3) Salary FROM Employees ORDER BY Salary DESC) AS t;

SELECT * FROM
(
    SELECT Fname, Salary, ROW_NUMBER() OVER (ORDER BY Salary DESC) AS RN
    FROM Employees
) AS t
WHERE RN = 3;

-- top 4 salary levels (ties included)
SELECT * FROM
(
    SELECT Fname, Salary, DENSE_RANK() OVER (ORDER BY Salary DESC) AS DR
    FROM Employees
) AS t
WHERE DR <= 4;

-- divide into 4 groups and get min salary of each group
SELECT Grp, MIN(Salary) AS MinSalary, COUNT(*) AS EmpCount
FROM
(
    SELECT Salary, NTILE(4) OVER (ORDER BY Salary DESC) AS Grp
    FROM Employees
    WHERE Salary IS NOT NULL
) AS t
GROUP BY Grp;

-- PARTITION BY: ranking inside every department
SELECT Fname, Dno, Salary,
       ROW_NUMBER() OVER (PARTITION BY Dno ORDER BY Salary DESC) AS RN
FROM Employees;

-- highest paid employee in each dept
SELECT * FROM
(
    SELECT Fname, Dno, Salary,
           ROW_NUMBER() OVER (PARTITION BY Dno ORDER BY Salary DESC) AS RN
    FROM Employees
    WHERE Dno IS NOT NULL
) AS t
WHERE RN = 1;

-- top 2 salaries in each dept (dense rank so ties stay)
SELECT * FROM
(
    SELECT Fname, Dno, Salary,
           DENSE_RANK() OVER (PARTITION BY Dno ORDER BY Salary DESC) AS DR
    FROM Employees
    WHERE Dno IS NOT NULL
) AS t
WHERE DR <= 2;

-- employee with most hours in each project
SELECT * FROM
(
    SELECT p.Pname, e.Fname, w.Hours,
           RANK() OVER (PARTITION BY p.Pname ORDER BY w.Hours DESC) AS RK
    FROM Works_On w
    JOIN Employees e ON e.SSN = w.ESSN
    JOIN Projects p  ON p.Pnumber = w.Pno
) AS t
WHERE RK = 1;
GO

--------------------------------------------------------------
-- data types test
--------------------------------------------------------------
CREATE TABLE DataTypes_Test
(
    Flag      BIT,
    Small     TINYINT,          -- 0..255
    Num       INT,
    Big       BIGINT,
    Price     DECIMAL(5, 2),    -- 5 digits, 2 after the point
    Money1    MONEY,
    Code      CHAR(5),          -- fixed
    Name      VARCHAR(50),      -- variable
    ArName    NVARCHAR(50),     -- unicode (arabic)
    OnlyDate  DATE,
    OnlyTime  TIME,
    DateTime1 DATETIME,
    Guid      UNIQUEIDENTIFIER DEFAULT NEWID()
);

INSERT INTO DataTypes_Test (Flag, Small, Num, Big, Price, Money1, Code, Name, ArName, OnlyDate, OnlyTime, DateTime1)
VALUES (1, 200, 50000, 9000000000, 333.44, 1500.5, 'AB', 'test', N'unicode text', '2024-05-01', '13:45:00', GETDATE());

-- INSERT INTO DataTypes_Test (Price) VALUES (3333.3);   -- error: overflow, max is 999.99
-- INSERT INTO DataTypes_Test (Small) VALUES (300);      -- error: tinyint max 255

SELECT * FROM DataTypes_Test;
DROP TABLE DataTypes_Test;

--------------------------------------------------------------
-- CASE / IIF
--------------------------------------------------------------
SELECT Fname, Salary,
       CASE
           WHEN Salary <= 800  THEN 'low'
           WHEN Salary <= 1500 THEN 'medium'
           WHEN Salary > 1500  THEN 'high'
           ELSE 'no value'
       END AS SalaryLevel
FROM Employees;

SELECT Fname, CASE Gender WHEN 'M' THEN 'Male' WHEN 'F' THEN 'Female' END AS Gender
FROM Employees;

SELECT Fname, IIF(Salary >= 1600, 'high', 'low') AS SalaryCategory FROM Employees;

-- raise depends on current salary (rolled back, just testing)
BEGIN TRAN;
    UPDATE Employees
    SET Salary = CASE
                     WHEN Salary <= 800  THEN Salary * 1.20
                     WHEN Salary <= 1500 THEN Salary * 1.10
                     ELSE Salary * 1.05
                 END;
    SELECT Fname, Salary FROM Employees;
ROLLBACK;

--------------------------------------------------------------
-- CONVERT / CAST / FORMAT
--------------------------------------------------------------
SELECT CONVERT(VARCHAR(20), GETDATE());
SELECT CAST(GETDATE() AS VARCHAR(20));
SELECT CONVERT(VARCHAR(20), GETDATE(), 102) AS [yyyy.mm.dd],
       CONVERT(VARCHAR(20), GETDATE(), 103) AS [dd/mm/yyyy],
       CONVERT(VARCHAR(20), GETDATE(), 104) AS [dd.mm.yyyy],
       CONVERT(VARCHAR(20), GETDATE(), 105) AS [dd-mm-yyyy];

SELECT FORMAT(GETDATE(), 'dd/MM/yyyy') AS CustomDate,
       FORMAT(GETDATE(), 'dddd')       AS DayName,
       FORMAT(GETDATE(), 'MMMM')       AS MonthName,
       FORMAT(GETDATE(), 'HH:mm:ss')   AS Time24,
       FORMAT(12345.6789, 'N2')        AS Number2,
       FORMAT(0.25, 'P')               AS Percentage;

SELECT Fname, FORMAT(BirthDate, 'dd MMM yyyy') AS Birth, FORMAT(Salary, 'C', 'en-US') AS Salary
FROM Employees;
GO

--------------------------------------------------------------
-- authentication / authorization
-- (server must be in mixed mode for SQL logins)
--------------------------------------------------------------
USE master;
GO
CREATE LOGIN HR_Login WITH PASSWORD = 'Hr@12345', CHECK_POLICY = OFF;
GO
USE CompanyDB;
GO
CREATE USER HR_User FOR LOGIN HR_Login;

GRANT SELECT ON Employees TO HR_User;
GRANT SELECT, INSERT ON Dependents TO HR_User;
DENY DELETE ON Employees TO HR_User;

-- test as that user
EXECUTE AS USER = 'HR_User';
    SELECT TOP (3) Fname FROM Employees;     -- works
    -- SELECT * FROM Projects;               -- permission error
REVERT;

REVOKE INSERT ON Dependents FROM HR_User;

-- clean up
DROP USER HR_User;
GO
USE master;
DROP LOGIN HR_Login;
GO
