/*
  Day 3 - Joins, string functions, LIKE, Normalization
  uses CompanyDB (day 2 file)
*/
USE CompanyDB;
GO

--------------------------------------------------------------
-- Joins
--------------------------------------------------------------
-- cross join (every employee with every department)
SELECT e.Fname, d.Dname
FROM Employees e CROSS JOIN Departments d;

-- inner join
SELECT e.Fname, e.Lname, d.Dname
FROM Employees e INNER JOIN Departments d ON e.Dno = d.Dnum;

-- left: all employees even Khaled who has no dept
SELECT e.Fname, d.Dname
FROM Employees e LEFT OUTER JOIN Departments d ON e.Dno = d.Dnum;

-- right: all departments even Research (no employees)
SELECT e.Fname, d.Dname
FROM Employees e RIGHT OUTER JOIN Departments d ON e.Dno = d.Dnum;

-- full: both of them
SELECT e.Fname, d.Dname
FROM Employees e FULL OUTER JOIN Departments d ON e.Dno = d.Dnum;

-- self join: employee and his supervisor
SELECT emp.Fname AS Employee, sup.Fname AS Supervisor
FROM Employees emp INNER JOIN Employees sup ON emp.SuperSSN = sup.SSN;

-- same but keep Kamel (no supervisor)
SELECT emp.Fname AS Employee, ISNULL(sup.Fname, 'No supervisor') AS Supervisor
FROM Employees emp LEFT JOIN Employees sup ON emp.SuperSSN = sup.SSN;

-- employee, project, hours
SELECT e.Fname, p.Pname, w.Hours
FROM Employees e
INNER JOIN Works_On w ON e.SSN = w.ESSN
INNER JOIN Projects p ON p.Pnumber = w.Pno;

-- + department name
SELECT e.Fname, p.Pname, w.Hours, d.Dname
FROM Employees e
INNER JOIN Works_On w   ON e.SSN = w.ESSN
INNER JOIN Projects p   ON p.Pnumber = w.Pno
INNER JOIN Departments d ON d.Dnum = e.Dno;

-- projects that nobody works on
SELECT p.Pname
FROM Projects p LEFT JOIN Works_On w ON p.Pnumber = w.Pno
WHERE w.ESSN IS NULL;

-- update with join: +10 hours for male employees
-- (inside a transaction so I can check then undo)
BEGIN TRAN;
    UPDATE w
    SET w.Hours += 10
    FROM Works_On w INNER JOIN Employees e ON e.SSN = w.ESSN
    WHERE e.Gender = 'M';

    SELECT * FROM Works_On;
ROLLBACK;

--------------------------------------------------------------
-- NULL handling and concatenation
--------------------------------------------------------------
SELECT Fname, ISNULL(Salary, 0) AS Salary FROM Employees;

SELECT Fname, COALESCE(CAST(Dno AS VARCHAR(10)), CAST(SuperSSN AS VARCHAR(10)), 'nothing') AS Info
FROM Employees;

-- + needs same type, and NULL makes the whole result NULL
SELECT Fname + ' ' + CONVERT(VARCHAR(10), Salary) AS EmpInfo FROM Employees;              -- Khaled -> NULL
SELECT Fname + ' ' + CONVERT(VARCHAR(10), ISNULL(Salary, 0)) AS EmpInfo FROM Employees;

-- CONCAT converts and treats NULL as empty string
SELECT CONCAT(Fname, ' ', Lname, ' - ', Salary) AS EmpInfo FROM Employees;

--------------------------------------------------------------
-- LIKE   ( _ one char , % zero or more )
--------------------------------------------------------------
SELECT Fname FROM Employees WHERE Fname LIKE '%a%';       -- contains a
SELECT Fname FROM Employees WHERE Fname LIKE '%a';        -- ends with a
SELECT Fname FROM Employees WHERE Fname LIKE 'a%';        -- starts with a
SELECT Fname FROM Employees WHERE Fname LIKE '_a%';       -- 2nd char a
SELECT Fname FROM Employees WHERE Fname LIKE 'm%a';       -- starts m ends a
SELECT Fname FROM Employees WHERE Fname LIKE '[am]%';     -- starts with a or m
SELECT Fname FROM Employees WHERE Fname LIKE '[^am]%';    -- not a or m
SELECT Fname FROM Employees WHERE Fname LIKE '[a-h]%';    -- a to h
SELECT Fname FROM Employees WHERE Fname LIKE '%[%]';      -- ends with %
SELECT Fname FROM Employees WHERE Fname LIKE '%[_]%';     -- has underscore

--------------------------------------------------------------
-- ORDER BY
--------------------------------------------------------------
SELECT Fname, Lname, Salary FROM Employees ORDER BY 3 DESC;           -- by column position
SELECT Fname, Dno, Salary FROM Employees ORDER BY Dno ASC, Salary DESC;

--------------------------------------------------------------
-- Normalization example
-- one big sheet of course registrations -> 1NF -> 2NF -> 3NF
--------------------------------------------------------------

-- 0NF: phones are many values in one cell, everything repeated
CREATE TABLE Reg_0NF
(
    StudentID   INT,
    StudentName VARCHAR(50),
    Phones      VARCHAR(100),      -- '0100..., 0111...'
    CourseID    INT,
    CourseName  VARCHAR(50),
    InstName    VARCHAR(50),
    InstEmail   VARCHAR(50),
    Grade       INT,
    ZipCode     VARCHAR(10),
    City        VARCHAR(30)
);

INSERT INTO Reg_0NF VALUES
(1, 'Omar', '0100111, 0111222', 10, 'SQL',  'Mona', 'mona@iti.eg', 90, '11511', 'Cairo'),
(1, 'Omar', '0100111, 0111222', 20, 'C#',   'Adel', 'adel@iti.eg', 80, '11511', 'Cairo'),
(2, 'Sara', '0122333',          10, 'SQL',  'Mona', 'mona@iti.eg', 70, '21500', 'Alex');

-- problems: change Mona's email -> update many rows (modification anomaly)
--           delete Sara -> may lose course info (deletion anomaly)

-- 1NF: atomic values, phones in their own table
CREATE TABLE N_Student
(
    StudentID   INT PRIMARY KEY,
    StudentName VARCHAR(50),
    ZipCode     VARCHAR(10),
    City        VARCHAR(30)        -- still here for now
);

CREATE TABLE N_StudentPhone
(
    StudentID INT REFERENCES N_Student(StudentID),
    Phone     VARCHAR(15),
    PRIMARY KEY (StudentID, Phone)
);

-- 2NF: remove partial dependency
-- (StudentID, CourseID) -> Grade   full dependency
-- CourseID -> CourseName, InstName  depends on part of the key -> own table
CREATE TABLE N_Instructor
(
    InstID    INT PRIMARY KEY,
    InstName  VARCHAR(50),
    InstEmail VARCHAR(50)
);

CREATE TABLE N_Course
(
    CourseID   INT PRIMARY KEY,
    CourseName VARCHAR(50),
    InstID     INT REFERENCES N_Instructor(InstID)
);

CREATE TABLE N_Registration
(
    StudentID INT REFERENCES N_Student(StudentID),
    CourseID  INT REFERENCES N_Course(CourseID),
    Grade     INT,
    PRIMARY KEY (StudentID, CourseID)
);

-- 3NF: remove transitive dependency StudentID -> ZipCode -> City
CREATE TABLE N_ZipCode
(
    ZipCode VARCHAR(10) PRIMARY KEY,
    City    VARCHAR(30)
);

ALTER TABLE N_Student DROP COLUMN City;
ALTER TABLE N_Student ADD CONSTRAINT FK_Student_Zip FOREIGN KEY (ZipCode) REFERENCES N_ZipCode(ZipCode);
GO

INSERT INTO N_ZipCode VALUES ('11511', 'Cairo'), ('21500', 'Alex');
INSERT INTO N_Student VALUES (1, 'Omar', '11511'), (2, 'Sara', '21500');
INSERT INTO N_StudentPhone VALUES (1, '0100111'), (1, '0111222'), (2, '0122333');
INSERT INTO N_Instructor VALUES (1, 'Mona', 'mona@iti.eg'), (2, 'Adel', 'adel@iti.eg');
INSERT INTO N_Course VALUES (10, 'SQL', 1), (20, 'C#', 2);
INSERT INTO N_Registration VALUES (1, 10, 90), (1, 20, 80), (2, 10, 70);

-- get the same sheet back from the normalized tables
SELECT s.StudentID, s.StudentName, c.CourseName, i.InstName, i.InstEmail, r.Grade, z.City
FROM N_Registration r
JOIN N_Student s    ON s.StudentID = r.StudentID
JOIN N_Course c     ON c.CourseID = r.CourseID
JOIN N_Instructor i ON i.InstID = c.InstID
JOIN N_ZipCode z    ON z.ZipCode = s.ZipCode;

-- now Mona's email is changed in one place only
UPDATE N_Instructor SET InstEmail = 'mona.s@iti.eg' WHERE InstID = 1;
GO

--------------------------------------------------------------
-- LAB
--------------------------------------------------------------
-- 1. dept id, name and its manager id and name
SELECT d.Dnum, d.Dname, e.SSN AS MgrSSN, e.Fname + ' ' + e.Lname AS Manager
FROM Departments d LEFT JOIN Employees e ON d.MgrSSN = e.SSN;

-- 2. departments and the projects under their control
SELECT d.Dname, p.Pname
FROM Departments d INNER JOIN Projects p ON d.Dnum = p.Dnum;

-- 3. all dependents data + name of the employee they depend on
SELECT e.Fname + ' ' + e.Lname AS EmpName, dp.*
FROM Dependents dp INNER JOIN Employees e ON dp.ESSN = e.SSN;

-- 4. projects in Cairo or Alex
SELECT Pnumber, Pname, Location FROM Projects WHERE City IN ('Cairo', 'Alex');

-- 5. projects whose name starts with A
SELECT * FROM Projects WHERE Pname LIKE 'A%';

-- 6. employees in dept 30 with salary between 1000 and 2000
SELECT * FROM Employees WHERE Dno = 30 AND Salary BETWEEN 1000 AND 2000;

-- 7. employees in dept 10 working >= 10 hours/week on Al Rabwah
SELECT e.Fname, e.Lname
FROM Employees e
JOIN Works_On w ON e.SSN = w.ESSN
JOIN Projects p ON p.Pnumber = w.Pno
WHERE e.Dno = 10 AND w.Hours >= 10 AND p.Pname = 'Al Rabwah';

-- 8. employees directly supervised by Kamel Mohamed
SELECT emp.Fname, emp.Lname
FROM Employees emp JOIN Employees sup ON emp.SuperSSN = sup.SSN
WHERE sup.Fname = 'Kamel' AND sup.Lname = 'Mohamed';

-- 9. employees and the projects they work on, sorted by project
SELECT e.Fname, e.Lname, p.Pname
FROM Employees e
JOIN Works_On w ON e.SSN = w.ESSN
JOIN Projects p ON p.Pnumber = w.Pno
ORDER BY p.Pname;

-- 10. projects in Cairo: number, dept name, manager last name, address, birth date
SELECT p.Pnumber, d.Dname, e.Lname, e.Address, e.BirthDate
FROM Projects p
JOIN Departments d ON p.Dnum = d.Dnum
JOIN Employees e   ON d.MgrSSN = e.SSN
WHERE p.City = 'Cairo';

-- 11. all data of the managers
SELECT DISTINCT e.*
FROM Employees e JOIN Departments d ON e.SSN = d.MgrSSN;

-- 12. all employees and their dependents even if they have none
SELECT e.Fname, e.Lname, dp.Dependent_Name, dp.Relationship
FROM Employees e LEFT JOIN Dependents dp ON e.SSN = dp.ESSN;

-- DML
-- 1. insert myself as new employee in dept 30
INSERT INTO Employees (SSN, Fname, Lname, BirthDate, Gender, Address, Salary, SuperSSN, Dno)
VALUES (102672, 'Mahmoud', 'Fouad', '2000-04-11', 'M', 'Cairo', 3000, 512463, 30);

-- 2. my friend, same dept, no salary / supervisor yet
INSERT INTO Employees (SSN, Fname, Lname, BirthDate, Gender, Address, Dno)
VALUES (102660, 'Tamer', 'Ezzat', '2000-12-25', 'M', 'Giza', 30);

-- 3. raise my salary by 20%
UPDATE Employees SET Salary = Salary * 1.2 WHERE SSN = 102672;

SELECT * FROM Employees WHERE Dno = 30;
