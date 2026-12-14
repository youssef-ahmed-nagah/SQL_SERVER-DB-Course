/*
  Day 2 - Mapping, SQL statements, creating DB
  Mapping Case 1 (Company) from day 1 into tables.
  This DB (CompanyDB) is the one I use in the rest of the days, so run this file first.

  Mapping steps I followed:
   1- strong entities -> tables (Employee, Department, Project)
   2- weak entity Dependent -> table, PK = owner PK + partial key (Dependent_Name)
   3- 1:1 manages -> manager SSN + hire date inside Department (total side)
   4- 1:N works for / controls / supervise -> FK on the N side
   5- M:N works on -> new table Works_On, composite PK + Hours
   6- multi-valued dept locations -> new table Dept_Locations
   7- unary supervise -> SuperSSN FK on the same table
*/

CREATE DATABASE CompanyDB;
GO
USE CompanyDB;
GO

CREATE TABLE Departments
(
    Dnum         INT PRIMARY KEY,
    Dname        VARCHAR(50) NOT NULL,
    MgrSSN       INT NULL,            -- FK added later (employees table not created yet)
    MgrStartDate DATE NULL
);

CREATE TABLE Employees
(
    SSN       INT PRIMARY KEY,
    Fname     VARCHAR(20) NOT NULL,   -- name composite -> Fname, Lname
    Lname     VARCHAR(20),
    BirthDate DATE,
    Gender    CHAR(1),
    Address   VARCHAR(50),
    Salary    INT,
    SuperSSN  INT NULL REFERENCES Employees(SSN),   -- unary (supervisor)
    Dno       INT NULL REFERENCES Departments(Dnum)
);

ALTER TABLE Departments
ADD CONSTRAINT FK_Dept_Mgr FOREIGN KEY (MgrSSN) REFERENCES Employees(SSN);

CREATE TABLE Dept_Locations
(
    Dnum     INT REFERENCES Departments(Dnum),
    Location VARCHAR(50),
    PRIMARY KEY (Dnum, Location)
);

CREATE TABLE Projects
(
    Pnumber  INT PRIMARY KEY,
    Pname    VARCHAR(50) NOT NULL,
    Location VARCHAR(50),
    City     VARCHAR(30),
    Dnum     INT NOT NULL REFERENCES Departments(Dnum)  -- project must have a dept
);

CREATE TABLE Works_On
(
    ESSN  INT REFERENCES Employees(SSN),
    Pno   INT REFERENCES Projects(Pnumber),
    Hours INT,
    PRIMARY KEY (ESSN, Pno)
);

-- weak entity: if the employee is deleted his dependents are deleted too
CREATE TABLE Dependents
(
    ESSN           INT REFERENCES Employees(SSN) ON DELETE CASCADE,
    Dependent_Name VARCHAR(30),
    Gender         CHAR(1),
    BirthDate      DATE,
    Relationship   VARCHAR(20),
    PRIMARY KEY (ESSN, Dependent_Name)
);
GO

--------------------------------------------------------------
-- data
-- departments first without managers, then employees, then set managers
--------------------------------------------------------------
INSERT INTO Departments (Dnum, Dname) VALUES
(10, 'Development'), (20, 'HR'), (30, 'Sales'), (40, 'Research');

INSERT INTO Employees (SSN, Fname, Lname, BirthDate, Gender, Address, Salary, SuperSSN, Dno) VALUES
(223344, 'Kamel',   'Mohamed', '1975-03-15', 'M', 'Cairo',    5000, NULL,   10),
(968574, 'Hany',    'Adel',    '1980-06-20', 'M', 'Giza',     4500, 223344, 10),
(321654, 'Mona',    'Samir',   '1984-11-02', 'F', 'Alex',     3800, 223344, 20),
(512463, 'Omar',    'Hassan',  '1983-08-12', 'M', 'Assiut',   4000, 223344, 30),
(112233, 'Ahmed',   'Ali',     '1990-01-10', 'M', 'Cairo',    1800, 968574, 10),
(112244, 'Nour',    'Ibrahim', '1993-05-25', 'F', 'Alex',     1500, 968574, 10),
(112255, 'Mostafa', 'Nasser',  '1995-07-09', 'M', 'Assiut',   1200, 968574, 10),
(223355, 'Aya',     'Sobhy',   '1996-02-14', 'F', 'Cairo',     900, 321654, 20),
(223366, 'Sara',    'Mahmoud', '1992-09-30', 'F', 'Mansoura', 1100, 321654, 20),
(512477, 'Ali',     'Fathy',   '1991-04-18', 'M', 'Alex',     2200, 512463, 30),
(512488, 'Amr',     'Abdo',    '1994-12-01', 'M', 'Assiut',   1600, 512463, 30),
(512499, 'Rana',    'Tarek',   '1997-10-22', 'F', 'Giza',      750, 512463, 30),
(669955, 'Khaled',  'Saeed',   '1998-03-03', 'M', 'Cairo',    NULL, 223344, NULL);  -- new, no dept / salary yet

UPDATE Departments SET MgrSSN = 968574, MgrStartDate = '2015-01-01' WHERE Dnum = 10;
UPDATE Departments SET MgrSSN = 321654, MgrStartDate = '2017-06-01' WHERE Dnum = 20;
UPDATE Departments SET MgrSSN = 512463, MgrStartDate = '2016-03-15' WHERE Dnum = 30;
-- 40 (Research) still has no manager and no employees

INSERT INTO Dept_Locations VALUES
(10, 'Cairo'), (10, 'Giza'), (20, 'Cairo'), (30, 'Alex'), (30, 'Assiut'), (40, 'Cairo');

INSERT INTO Projects VALUES
(100, 'Al Rabwah',       'Sheikh Zayed', 'Giza',  10),
(200, 'Al Rehab',        'New Cairo',    'Cairo', 10),
(300, 'Amon',            'Smouha',       'Alex',  30),
(400, 'Payroll System',  'Downtown',     'Cairo', 20),
(500, 'Mobile App',      'Maadi',        'Cairo', 30),
(600, 'Data Warehouse',  'Nasr City',    'Cairo', 10);   -- nobody works on it yet

INSERT INTO Works_On VALUES
(112233, 100, 20), (112233, 200, 15), (112244, 100, 8),  (112255, 100, 12),
(112255, 200, 25), (968574, 200, 10), (223355, 400, 30), (223366, 400, 20),
(512477, 300, 25), (512477, 500, 10), (512488, 500, 30), (512499, 300, 15),
(223344, 100, 5),  (321654, 400, 10), (512463, 500, 8),  (669955, 500, NULL);

INSERT INTO Dependents VALUES
(223344, 'Hoda',  'F', '1978-05-05', 'Wife'),
(223344, 'Karim', 'M', '2005-09-10', 'Son'),
(968574, 'Laila', 'F', '2010-01-20', 'Daughter'),
(512463, 'Malak', 'F', '2012-07-07', 'Daughter'),
(512463, 'Ziad',  'M', '2015-03-12', 'Son'),
(112233, 'Salma', 'F', '1992-02-02', 'Wife');
GO

--------------------------------------------------------------
-- DDL practice on a test table
--------------------------------------------------------------
CREATE TABLE Test_Emp
(
    EmpID        INT PRIMARY KEY,
    EmpName      VARCHAR(50),
    Age          INT NOT NULL,
    HireDate     DATE DEFAULT GETDATE(),
    Address      VARCHAR(50) DEFAULT 'Cairo',
    DepartmentID INT
);

ALTER TABLE Test_Emp ADD Salary INT;
ALTER TABLE Test_Emp ALTER COLUMN Salary BIGINT;
ALTER TABLE Test_Emp DROP COLUMN Salary;

--------------------------------------------------------------
-- DML
--------------------------------------------------------------
-- all columns
INSERT INTO Test_Emp (EmpID, EmpName, Age, HireDate, Address, DepartmentID)
VALUES (1, 'Hassan', 25, '2022-10-01', 'Assiut', 10);

-- some columns (HireDate and Address take the default)
INSERT INTO Test_Emp (EmpID, EmpName, Age) VALUES (2, 'Mai', 23);

-- many rows in one insert
INSERT INTO Test_Emp (EmpID, EmpName, Age) VALUES
(3, 'Ramy', 30), (4, 'Ola', 27), (5, 'Fady', 22);

SELECT * FROM Test_Emp;

UPDATE Test_Emp SET EmpName = 'Ola Gamal' WHERE EmpID = 4;
UPDATE Test_Emp SET Age = Age + 1;                 -- all rows
UPDATE Test_Emp SET DepartmentID = 20 WHERE DepartmentID IS NULL;

DELETE FROM Test_Emp WHERE EmpID = 5;

SELECT * FROM Test_Emp;

DELETE FROM Test_Emp;     -- table still there but empty
DROP TABLE Test_Emp;      -- table gone

--------------------------------------------------------------
-- DQL basics on CompanyDB
--------------------------------------------------------------
SELECT * FROM Employees;

SELECT SSN, Fname, Salary FROM Employees WHERE SSN = 112233;

SELECT Fname, Salary FROM Employees ORDER BY Salary;        -- asc by default
SELECT Fname, Salary FROM Employees ORDER BY Salary DESC;

SELECT Fname + ' ' + Lname AS [Full Name], Salary * 12 AS AnnualSalary
FROM Employees;

-- NULL can't be compared with = or !=
SELECT * FROM Employees WHERE Salary = NULL;       -- returns nothing
SELECT * FROM Employees WHERE Salary IS NULL;
SELECT * FROM Employees WHERE Dno IS NOT NULL AND Salary > 2000;

SELECT DISTINCT Address FROM Employees;
SELECT * FROM Employees WHERE Address IN ('Alex', 'Assiut');
SELECT * FROM Employees WHERE Salary BETWEEN 1000 AND 2000;
SELECT * FROM Employees WHERE Fname LIKE 'A%';

--------------------------------------------------------------
-- TCL quick test (nothing is saved because of rollback)
--------------------------------------------------------------
BEGIN TRANSACTION;
    UPDATE Employees SET Salary = 0;
    SELECT Fname, Salary FROM Employees;
ROLLBACK;

SELECT Fname, Salary FROM Employees;   -- salaries are back

--------------------------------------------------------------
-- LAB 2
--------------------------------------------------------------
-- 1. all employees data
SELECT * FROM Employees;

-- 2. first name, last name, salary, dept number
SELECT Fname, Lname, Salary, Dno FROM Employees;

-- 3. project names, locations and the dept responsible
SELECT Pname, Location, Dnum FROM Projects;

-- 4. full name + annual commission (10% of annual salary)
SELECT Fname + ' ' + Lname AS FullName, Salary * 12 * 0.10 AS [Annual Comm]
FROM Employees;

-- 5. ids and names who earn more than 1000 monthly
SELECT SSN, Fname + ' ' + Lname AS FullName FROM Employees WHERE Salary > 1000;

-- 6. ids and names who earn more than 10000 annually
SELECT SSN, Fname + ' ' + Lname AS FullName FROM Employees WHERE Salary * 12 > 10000;

-- 7. names and salaries of female employees
SELECT Fname, Lname, Salary FROM Employees WHERE Gender = 'F';

-- 8. dept id and name managed by manager 968574
SELECT Dnum, Dname FROM Departments WHERE MgrSSN = 968574;

-- 9. projects controlled by dept 10
SELECT Pnumber, Pname, Location FROM Projects WHERE Dnum = 10;
