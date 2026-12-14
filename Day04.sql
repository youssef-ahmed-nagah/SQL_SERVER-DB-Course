/*
  Day 4 - Aggregate functions, GROUP BY / HAVING, Subqueries, UNION family, EERD
  uses CompanyDB
*/
USE CompanyDB;
GO

--------------------------------------------------------------
-- aggregate functions
--------------------------------------------------------------
SELECT COUNT(*)      AS AllRows    FROM Employees;
SELECT COUNT(Salary) AS HaveSalary FROM Employees;    -- NULLs not counted
SELECT SUM(Salary) AS Total, AVG(Salary) AS Average, MIN(Salary) AS MinSal, MAX(Salary) AS MaxSal
FROM Employees;

-- AVG ignores NULL, these two give different results
SELECT AVG(Salary)            AS AvgIgnoringNull FROM Employees;
SELECT AVG(ISNULL(Salary, 0)) AS AvgNullAsZero   FROM Employees;
SELECT SUM(Salary) / COUNT(*) AS SameAsAbove     FROM Employees;

--------------------------------------------------------------
-- GROUP BY  (any normal column in select must be in group by)
--------------------------------------------------------------
SELECT Dno, MIN(Salary) AS MinSalary
FROM Employees
GROUP BY Dno;

SELECT Gender, COUNT(SSN) AS EmpCount
FROM Employees
GROUP BY Gender;

SELECT Gender, COUNT(SSN) AS EmpCount
FROM Employees
WHERE Dno IN (10, 20)
GROUP BY Gender;

-- employees count per dept for addresses starting with A
SELECT Dno, COUNT(SSN) AS EmpCount
FROM Employees
WHERE Address LIKE 'a%'
GROUP BY Dno;

-- group by two columns
SELECT Dno, Gender, COUNT(*) AS EmpCount, SUM(Salary) AS TotalSalary
FROM Employees
GROUP BY Dno, Gender
ORDER BY Dno;

-- with join so I can show dept name
SELECT d.Dnum, d.Dname, COUNT(e.SSN) AS EmpCount, SUM(e.Salary) AS TotalSalary
FROM Departments d LEFT JOIN Employees e ON d.Dnum = e.Dno
GROUP BY d.Dnum, d.Dname;

-- total hours on each project
SELECT p.Pname, SUM(w.Hours) AS TotalHours, COUNT(w.ESSN) AS Workers
FROM Projects p JOIN Works_On w ON p.Pnumber = w.Pno
GROUP BY p.Pname;

--------------------------------------------------------------
-- HAVING  (filter on groups, WHERE filters rows)
--------------------------------------------------------------
SELECT Gender, SUM(Salary) AS TotalSalary
FROM Employees
GROUP BY Gender
HAVING SUM(Salary) > 10000;

SELECT Dno, SUM(Salary) AS TotalSalary
FROM Employees
WHERE Address LIKE 'a%'
GROUP BY Dno
HAVING SUM(Salary) > 2000;

-- depts with more than 3 employees
SELECT Dno, COUNT(*) AS EmpCount
FROM Employees
WHERE Dno IS NOT NULL
GROUP BY Dno
HAVING COUNT(*) > 3;

-- execution order: FROM -> WHERE -> GROUP BY -> HAVING -> SELECT -> ORDER BY
SELECT Dno, COUNT(SSN) AS EmpCount
FROM Employees
WHERE Salary > 1000
GROUP BY Dno
HAVING COUNT(SSN) >= 2
ORDER BY EmpCount DESC;          -- alias works in ORDER BY only (it runs after SELECT)

--------------------------------------------------------------
-- Subqueries
--------------------------------------------------------------
-- SELECT * FROM Employees WHERE Salary > AVG(Salary);   -- error, aggregate not allowed in WHERE

SELECT Fname, Salary
FROM Employees
WHERE Salary > (SELECT AVG(Salary) FROM Employees);

-- show the avg next to each row
SELECT Fname, Salary, (SELECT AVG(Salary) FROM Employees) AS AvgSalary
FROM Employees;

-- employee with the max salary
SELECT * FROM Employees
WHERE Salary = (SELECT MAX(Salary) FROM Employees);

-- departments that have employees (IN)
SELECT Dname FROM Departments
WHERE Dnum IN (SELECT DISTINCT Dno FROM Employees WHERE Dno IS NOT NULL);

-- same result with join (better performance)
SELECT DISTINCT d.Dname
FROM Departments d INNER JOIN Employees e ON d.Dnum = e.Dno;

-- employees who have no dependents
SELECT Fname, Lname FROM Employees
WHERE SSN NOT IN (SELECT ESSN FROM Dependents);

-- employees who work on a project in Cairo (EXISTS)
SELECT e.Fname
FROM Employees e
WHERE EXISTS (SELECT 1
              FROM Works_On w JOIN Projects p ON w.Pno = p.Pnumber
              WHERE w.ESSN = e.SSN AND p.City = 'Cairo');

-- subquery + DML
BEGIN TRAN;
    UPDATE Works_On SET Hours = Hours + 10
    WHERE ESSN IN (SELECT SSN FROM Employees WHERE Gender = 'M');

    DELETE FROM Works_On
    WHERE Pno IN (SELECT Pnumber FROM Projects WHERE City = 'Alex');

    SELECT * FROM Works_On;
ROLLBACK;

--------------------------------------------------------------
-- UNION family  (same number of columns + compatible types)
--------------------------------------------------------------
-- employee names + dependent names in one list
SELECT Fname FROM Employees
UNION ALL                       -- keeps duplicates
SELECT Dependent_Name FROM Dependents;

SELECT Address FROM Employees
UNION                           -- removes duplicates
SELECT City FROM Projects;

-- cities that have employees and projects
SELECT Address FROM Employees
INTERSECT
SELECT City FROM Projects;

-- employee cities that have no projects
SELECT Address FROM Employees
EXCEPT
SELECT City FROM Projects;

-- SSNs of employees who are managers OR supervisors
SELECT MgrSSN FROM Departments WHERE MgrSSN IS NOT NULL
UNION
SELECT SuperSSN FROM Employees WHERE SuperSSN IS NOT NULL;

--------------------------------------------------------------
-- built in functions
--------------------------------------------------------------
SELECT GETDATE() AS Now, YEAR(GETDATE()) AS ThisYear, MONTH(GETDATE()) AS ThisMonth;
SELECT CONVERT(VARCHAR(10), GETDATE(), 101) AS FormattedDate;
SELECT Fname, SUBSTRING(Fname, 1, 3) AS First3 FROM Employees;
SELECT Fname, YEAR(GETDATE()) - YEAR(BirthDate) AS Age FROM Employees;
SELECT DB_NAME() AS CurrentDB, SUSER_NAME() AS LoginName;
GO

--------------------------------------------------------------
-- EERD mapping (supertype / subtype)
-- every entity -> table, PK of supertype is PK + FK in subtypes
--------------------------------------------------------------

-- case 1: total + disjoint -> one discriminator column
CREATE TABLE Student
(
    StudentID      INT PRIMARY KEY,
    Name           VARCHAR(50) NOT NULL,
    EnrollmentDate DATE,
    StudentType    VARCHAR(15) NOT NULL CHECK (StudentType IN ('Undergraduate', 'Postgraduate'))
);

CREATE TABLE Undergraduate
(
    StudentID INT PRIMARY KEY REFERENCES Student(StudentID),
    GPA       DECIMAL(3, 2)
);

CREATE TABLE Postgraduate
(
    StudentID     INT PRIMARY KEY REFERENCES Student(StudentID),
    ResearchTopic VARCHAR(100)
);

-- any relation goes to the supertype
CREATE TABLE Enrollments
(
    EnrollmentID INT PRIMARY KEY,
    StudentID    INT REFERENCES Student(StudentID),
    CourseName   VARCHAR(50)
);

INSERT INTO Student VALUES
(1, 'Hazem', '2023-09-01', 'Undergraduate'),
(2, 'Dina',  '2023-09-01', 'Undergraduate'),
(3, 'Waleed','2022-10-01', 'Postgraduate');

INSERT INTO Undergraduate VALUES (1, 3.40), (2, 2.85);
INSERT INTO Postgraduate  VALUES (3, 'Query optimization');
INSERT INTO Enrollments   VALUES (1, 1, 'SQL'), (2, 3, 'Data Mining');

-- get each student with his specific data
SELECT s.StudentID, s.Name, s.StudentType, u.GPA, p.ResearchTopic
FROM Student s
LEFT JOIN Undergraduate u ON s.StudentID = u.StudentID
LEFT JOIN Postgraduate  p ON s.StudentID = p.StudentID;

-- case 2: partial + overlap -> flag for each subtype
CREATE TABLE Person
(
    PersonID     INT PRIMARY KEY,
    Name         VARCHAR(50),
    IsEmployee   BIT DEFAULT 0,
    IsStudentFlg BIT DEFAULT 0
);

CREATE TABLE P_Employee (PersonID INT PRIMARY KEY REFERENCES Person(PersonID), Salary INT);
CREATE TABLE P_Student  (PersonID INT PRIMARY KEY REFERENCES Person(PersonID), Faculty VARCHAR(50));

INSERT INTO Person VALUES (1, 'Bassem', 1, 1), (2, 'Heba', 1, 0), (3, 'Lamia', 0, 0);
INSERT INTO P_Employee VALUES (1, 4000), (2, 3500);
INSERT INTO P_Student  VALUES (1, 'Engineering');

-- Bassem is in both (overlap), Lamia in none (partial)
SELECT p.Name, e.Salary, s.Faculty
FROM Person p
LEFT JOIN P_Employee e ON p.PersonID = e.PersonID
LEFT JOIN P_Student  s ON p.PersonID = s.PersonID;
