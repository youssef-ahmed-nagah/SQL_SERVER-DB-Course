/*
  Day 1 - DB Design, ERD
  Case 2 (ITI) from the lab, turned into tables so I can see the ERD in SQL Server.

  Entities  : Student, Department, Instructor, Course, Topic
  Relations : Student  - Department  (M:1)
              Student  - Course      (M:N)  + grade
              Instructor - Department (M:1) works in
              Instructor - Department (1:1) manages + hiring date
              Instructor - Course    (M:N)  + evaluation
              Course   - Topic       (M:1)
*/

CREATE DATABASE ITI_DB;
GO
USE ITI_DB;
GO

-- strong entity
CREATE TABLE Topic
(
    Top_Id   INT PRIMARY KEY,
    Top_Name VARCHAR(50) NOT NULL
);

-- dept manager FK is added after Instructor is created (they point to each other)
CREATE TABLE Department
(
    Dept_Id          INT PRIMARY KEY,
    Dept_Name        VARCHAR(50) NOT NULL,
    Dept_Manager     INT NULL,
    Manager_HireDate DATE NULL
);

CREATE TABLE Instructor
(
    Ins_Id       INT PRIMARY KEY,
    Ins_Name     VARCHAR(50) NOT NULL,
    Ins_Salary   INT,
    Ins_HourRate INT,
    Ins_Bonus    INT,
    Ins_Address  VARCHAR(100),
    Dept_Id      INT REFERENCES Department(Dept_Id)   -- each instructor in ONE dept
);

-- 1:1 manages (one instructor manages the department)
ALTER TABLE Department
ADD CONSTRAINT FK_Dept_Manager FOREIGN KEY (Dept_Manager) REFERENCES Instructor(Ins_Id);

-- name is composite -> split into first / last
-- age is derived from birth date so I store the birth date only
CREATE TABLE Student
(
    St_Id        INT PRIMARY KEY,
    St_Fname     VARCHAR(30) NOT NULL,
    St_Lname     VARCHAR(30),
    St_BirthDate DATE,
    St_Address   VARCHAR(100),
    St_Email     VARCHAR(100) UNIQUE,     -- candidate key not chosen as PK = alternate key
    Dept_Id      INT REFERENCES Department(Dept_Id)
);

-- not in the case, added it to try a multi-valued attribute (student has many phones)
CREATE TABLE Student_Phone
(
    St_Id INT REFERENCES Student(St_Id),
    Phone VARCHAR(15),
    PRIMARY KEY (St_Id, Phone)
);

-- course must belong to one topic (total participation) -> NOT NULL
CREATE TABLE Course
(
    Crs_Id          INT PRIMARY KEY,
    Crs_Name        VARCHAR(50) NOT NULL,
    Crs_Duration    INT,
    Crs_Description VARCHAR(200),
    Top_Id          INT NOT NULL REFERENCES Topic(Top_Id)
);

-- M:N student takes course, grade is attribute on the relation
CREATE TABLE Stud_Course
(
    St_Id  INT REFERENCES Student(St_Id),
    Crs_Id INT REFERENCES Course(Crs_Id),
    Grade  INT,
    PRIMARY KEY (St_Id, Crs_Id)          -- composite key
);

-- M:N instructor teaches course, evaluation on the relation
CREATE TABLE Ins_Course
(
    Ins_Id     INT REFERENCES Instructor(Ins_Id),
    Crs_Id     INT REFERENCES Course(Crs_Id),
    Evaluation VARCHAR(20),
    PRIMARY KEY (Ins_Id, Crs_Id)
);
GO

--------------------------------------------------------------
-- some data to test
--------------------------------------------------------------
INSERT INTO Topic VALUES (1, 'Programming'), (2, 'Database'), (3, 'Web');

INSERT INTO Department (Dept_Id, Dept_Name) VALUES
(10, 'SD'), (20, 'Data Science'), (30, 'Front End');

INSERT INTO Instructor VALUES
(1, 'Ahmed Mostafa', 9000, 150, 500, 'Cairo', 10),
(2, 'Mona Adel',     8500, 140, 300, 'Giza',  20),
(3, 'Hassan Ali',    7000, 120, NULL, 'Alex', 30),
(4, 'Sherif Nabil',  6000, 100, 200, 'Cairo', 10);

UPDATE Department SET Dept_Manager = 1, Manager_HireDate = '2019-09-01' WHERE Dept_Id = 10;
UPDATE Department SET Dept_Manager = 2, Manager_HireDate = '2020-02-15' WHERE Dept_Id = 20;
UPDATE Department SET Dept_Manager = 3, Manager_HireDate = '2021-01-10' WHERE Dept_Id = 30;

INSERT INTO Student VALUES
(1, 'Omar',  'Khaled', '2000-05-12', 'Cairo',   'omar.k@mail.com',  10),
(2, 'Sara',  'Fawzy',  '2001-03-02', 'Alex',    'sara.f@mail.com',  20),
(3, 'Ali',   'Samy',   '1999-11-20', 'Assiut',  'ali.s@mail.com',   10),
(4, 'Nada',  'Hamdy',  '2000-08-08', 'Mansoura', NULL,              30),
(5, 'Karim', NULL,     NULL,         'Giza',    'karim@mail.com',   NULL);

INSERT INTO Student_Phone VALUES (1, '01001234567'), (1, '01112223334'), (2, '01234567890');

INSERT INTO Course VALUES
(100, 'C#',          40, 'OOP using C#',       1),
(200, 'SQL Server',  30, 'T-SQL and DB design', 2),
(300, 'HTML & CSS',  20, NULL,                  3),
(400, 'Python',      35, 'basics + pandas',    1);

INSERT INTO Stud_Course VALUES
(1, 100, 85), (1, 200, 90), (2, 200, 77), (2, 400, 88), (3, 100, 60), (4, 300, 95);

INSERT INTO Ins_Course VALUES
(1, 100, 'Good'), (4, 100, 'Very Good'), (2, 200, 'Excellent'), (2, 400, 'Good'), (3, 300, 'Very Good');

--------------------------------------------------------------
-- check
--------------------------------------------------------------
SELECT * FROM Department;
SELECT * FROM Instructor;
SELECT * FROM Student;
SELECT * FROM Course;
SELECT * FROM Stud_Course;
SELECT * FROM Ins_Course;

-- derived attribute (age) calculated not stored
SELECT St_Id, St_Fname, YEAR(GETDATE()) - YEAR(St_BirthDate) AS Age
FROM Student;

-- this should fail: course 999 doesn't exist (FK keeps the relation correct)
-- INSERT INTO Stud_Course VALUES (1, 999, 50);
GO

--------------------------------------------------------------
-- extra: ternary relationship from the slides
-- supplier supplies product to customer -> junction table with 3 FKs
--------------------------------------------------------------
CREATE TABLE Supplier (SupplierID INT PRIMARY KEY, SupplierName VARCHAR(50));
CREATE TABLE Product  (ProductID  INT PRIMARY KEY, ProductName  VARCHAR(50));
CREATE TABLE Customer (CustomerID INT PRIMARY KEY, CustomerName VARCHAR(50));

CREATE TABLE Supply
(
    SupplyID   INT PRIMARY KEY,     -- own id, the 3 FKs could repeat
    SupplierID INT REFERENCES Supplier(SupplierID),
    ProductID  INT REFERENCES Product(ProductID),
    CustomerID INT REFERENCES Customer(CustomerID),
    Quantity   INT
);

INSERT INTO Supplier VALUES (1, 'El Nasr'), (2, 'Delta');
INSERT INTO Product  VALUES (1, 'Laptop'), (2, 'Printer');
INSERT INTO Customer VALUES (1, 'ITI'), (2, 'Banque Misr');
INSERT INTO Supply   VALUES (1, 1, 1, 1, 20), (2, 2, 2, 1, 5), (3, 1, 1, 2, 7);

SELECT * FROM Supply;
