USE master;
GO

--------------------------------------------------------------
-- DB with primary (.mdf) + secondary file (.ndf) in another filegroup + log (.ldf)
--------------------------------------------------------------
CREATE DATABASE HR_DB
ON PRIMARY
(
    NAME = HR_DB_Data,
    FILENAME = 'D:\SQLData\HR_DB_Data.mdf',
    SIZE = 10MB, MAXSIZE = 100MB, FILEGROWTH = 5MB
),
FILEGROUP Archive_FG
(
    NAME = HR_DB_Archive,
    FILENAME = 'D:\SQLData\HR_DB_Archive.ndf',   -- better on another disk if available
    SIZE = 5MB, MAXSIZE = 50MB, FILEGROWTH = 5MB
)
LOG ON
(
    NAME = HR_DB_Log,
    FILENAME = 'D:\SQLData\HR_DB_Log.ldf',
    SIZE = 5MB, MAXSIZE = 50MB, FILEGROWTH = 1MB
);
GO

USE HR_DB;
GO

-- see the files of the DB
SELECT name, physical_name, type_desc, size * 8 / 1024 AS SizeMB FROM sys.database_files;

--------------------------------------------------------------
-- tables with all constraint types
--------------------------------------------------------------
CREATE TABLE Department
(
    Dept_Id   INT PRIMARY KEY,
    Dept_Name VARCHAR(30) NOT NULL UNIQUE
);

INSERT INTO Department VALUES (0, 'Not assigned'), (10, 'IT'), (20, 'HR'), (30, 'Sales');

CREATE TABLE Employee
(
    Emp_Id      INT IDENTITY(1, 1),                       -- auto number
    Emp_Name    VARCHAR(30) NOT NULL,
    National_Id CHAR(14) NOT NULL,
    Address     VARCHAR(20) DEFAULT 'cairo',
    Hire_Date   DATE DEFAULT GETDATE(),
    Salary      INT,
    Overtime    INT,
    Net_Salary  AS (ISNULL(Salary, 0) + ISNULL(Overtime, 0)) PERSISTED,   -- computed + stored
    BirthDate   DATE,
    Age         AS (YEAR(GETDATE()) - YEAR(BirthDate)),                  -- computed, not stored
    Gender      CHAR(1),
    Hour_Rate   INT NOT NULL,
    Phone2      VARCHAR(15) SPARSE NULL,                  -- mostly NULL -> sparse saves space
    Dept_Id     INT DEFAULT 0,

    CONSTRAINT PK_Employee  PRIMARY KEY (Emp_Id),
    CONSTRAINT UQ_NationalId UNIQUE (National_Id),
    CONSTRAINT CK_Salary    CHECK (Salary > 1200),
    CONSTRAINT CK_Overtime  CHECK (Overtime BETWEEN 100 AND 500),
    CONSTRAINT CK_Address   CHECK (Address IN ('cairo', 'alex', 'giza', 'assiut')),  -- default must pass the check
    CONSTRAINT CK_Gender    CHECK (Gender IN ('M', 'F')),
    CONSTRAINT FK_Emp_Dept  FOREIGN KEY (Dept_Id) REFERENCES Department(Dept_Id)
        ON DELETE SET DEFAULT        -- dept deleted -> employee goes to dept 0
        ON UPDATE CASCADE            -- dept id changed -> changed here too
);

INSERT INTO Employee (Emp_Name, National_Id, Address, Salary, Overtime, BirthDate, Gender, Hour_Rate, Dept_Id)
VALUES ('Ahmed Samir', '29001011234567', 'alex',  3000, 200, '1990-01-01', 'M', 150, 10),
       ('Mai Hassan',  '29505051234567', DEFAULT, 2500, NULL, '1995-05-05', 'F', 120, 20),
       ('Fady Nabil',  '29303031234567', 'giza',  1800, 150, '1993-03-03', 'M', 110, 30);

SELECT * FROM Employee;

-- each of these fails because of a constraint (run one by one to see the message)
-- INSERT INTO Employee (Emp_Name, National_Id, Salary, Hour_Rate) VALUES ('x', '29001011234567', 2000, 100);  -- UQ_NationalId
-- INSERT INTO Employee (Emp_Name, National_Id, Salary, Hour_Rate) VALUES ('x', '11111111111111', 900, 100);   -- CK_Salary
-- INSERT INTO Employee (Emp_Name, National_Id, Address, Hour_Rate) VALUES ('x', '22222222222222', 'aswan', 100); -- CK_Address
-- INSERT INTO Employee (Emp_Name, National_Id, Hour_Rate, Dept_Id) VALUES ('x', '33333333333333', 100, 99);   -- FK

-- cascade update + set default on delete
UPDATE Department SET Dept_Id = 31 WHERE Dept_Id = 30;
SELECT Emp_Name, Dept_Id FROM Employee;      -- Fady now in 31

DELETE FROM Department WHERE Dept_Id = 31;
SELECT Emp_Name, Dept_Id FROM Employee;      -- Fady now in 0

--------------------------------------------------------------
-- add / drop constraint after creating the table
--------------------------------------------------------------
ALTER TABLE Employee ADD CONSTRAINT CK_HourRate CHECK (Hour_Rate > 100);

-- this one fails, Mai and Fady already have hour rate < 130
-- ALTER TABLE Employee ADD CONSTRAINT CK_HourRate2 CHECK (Hour_Rate > 130);

-- WITH NOCHECK -> applies on new data only
ALTER TABLE Employee WITH NOCHECK ADD CONSTRAINT CK_HourRate2 CHECK (Hour_Rate > 130);

ALTER TABLE Employee DROP CONSTRAINT CK_HourRate2;

EXEC sp_helpconstraint 'Employee';

--------------------------------------------------------------
-- table on the secondary filegroup
--------------------------------------------------------------
CREATE TABLE Old_Salaries
(
    Emp_Id INT,
    Salary INT,
    Year1  INT
) ON Archive_FG;

INSERT INTO Old_Salaries VALUES (1, 2500, 2022), (1, 2800, 2023), (2, 2000, 2023);
GO

--------------------------------------------------------------
-- DELETE vs TRUNCATE (identity)
--------------------------------------------------------------
CREATE TABLE Log_Test (Id INT IDENTITY(1, 1), Msg VARCHAR(20));
INSERT INTO Log_Test VALUES ('a'), ('b'), ('c');

DELETE FROM Log_Test;
INSERT INTO Log_Test VALUES ('after delete');
SELECT * FROM Log_Test;            -- id = 4, identity continues

TRUNCATE TABLE Log_Test;
INSERT INTO Log_Test VALUES ('after truncate');
SELECT * FROM Log_Test;            -- id = 1, identity reset

-- empty one column only (keeps the column)
UPDATE Employee SET Phone2 = NULL;

DROP TABLE Log_Test;               -- table + metadata gone
GO

--------------------------------------------------------------
-- Schemas
--------------------------------------------------------------
CREATE SCHEMA HR;
GO
CREATE SCHEMA Sales;
GO

ALTER SCHEMA HR TRANSFER dbo.Old_Salaries;

SELECT * FROM HR.Old_Salaries;
-- SELECT * FROM Old_Salaries;     -- error, it's not in dbo anymore

-- same table name in two schemas is ok
CREATE TABLE Sales.Employee (Id INT, Name VARCHAR(30), Target INT);
INSERT INTO Sales.Employee VALUES (1, 'Rami', 50000);

SELECT * FROM dbo.Employee;
SELECT * FROM Sales.Employee;

-- list the schemas and their tables
SELECT s.name AS SchemaName, t.name AS TableName
FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id;
GO

--------------------------------------------------------------
-- Synonym (short name for an object)
--------------------------------------------------------------
CREATE SYNONYM OldSal FOR HR.Old_Salaries;
SELECT * FROM OldSal;

-- if the table is renamed I only recreate the synonym
EXEC sp_rename 'HR.Old_Salaries', 'Salary_History';
DROP SYNONYM OldSal;
CREATE SYNONYM OldSal FOR HR.Salary_History;
SELECT * FROM OldSal;
GO

--------------------------------------------------------------
-- Rules, Defaults, user defined data type (old way, shared between tables)
--------------------------------------------------------------
CREATE RULE r_positive AS @x > 0;
GO
CREATE DEFAULT d_dept AS 'General';
GO

CREATE TABLE Branch
(
    Branch_Id  INT,
    Branch_Dep VARCHAR(20),
    Employees  INT
);

EXEC sp_bindrule 'r_positive', 'Branch.Employees';
EXEC sp_bindefault 'd_dept', 'Branch.Branch_Dep';

INSERT INTO Branch (Branch_Id, Employees) VALUES (1, 15);     -- dep = General
-- INSERT INTO Branch VALUES (2, 'IT', -3);                    -- rule error
SELECT * FROM Branch;
GO

-- new data type: int > 1000 with default 1200
CREATE RULE r_salary AS @x > 1000;
GO
CREATE DEFAULT d_salary AS 1200;
GO
EXEC sp_addtype SalaryDT, 'INT';
EXEC sp_bindrule 'r_salary', 'SalaryDT';
EXEC sp_bindefault 'd_salary', 'SalaryDT';
GO

CREATE TABLE Trainee
(
    Id     INT,
    Salary SalaryDT
);

INSERT INTO Trainee (Id) VALUES (1);           -- salary = 1200
INSERT INTO Trainee VALUES (2, 1500);
-- INSERT INTO Trainee VALUES (3, 500);        -- rule error
SELECT * FROM Trainee;

-- to drop a rule: unbind first
EXEC sp_unbindrule 'Branch.Employees';
DROP RULE r_positive;
EXEC sp_unbindefault 'Branch.Branch_Dep';
DROP DEFAULT d_dept;
GO

--------------------------------------------------------------
-- permissions on a whole schema
--------------------------------------------------------------
CREATE LOGIN Sales_Login WITH PASSWORD = 'Sales@123', CHECK_POLICY = OFF;
CREATE USER Sales_User FOR LOGIN Sales_Login;

GRANT SELECT, INSERT ON SCHEMA::Sales TO Sales_User;
DENY  DELETE ON SCHEMA::Sales TO Sales_User;

EXECUTE AS USER = 'Sales_User';
    SELECT * FROM Sales.Employee;        -- ok
    -- SELECT * FROM dbo.Employee;       -- no permission
REVERT;

DROP USER Sales_User;
DROP LOGIN Sales_Login;
