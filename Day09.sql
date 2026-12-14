/*
  Day 9 - Stored procedures, Triggers, OUTPUT clause, XML (FOR XML / OPENXML)
  uses CompanyDB
*/
USE CompanyDB;
GO

--------------------------------------------------------------
-- Stored procedures
--------------------------------------------------------------
-- simple, no parameters
CREATE PROCEDURE GetAllEmps
AS
    SELECT SSN, Fname, Lname, Salary, Dno FROM Employees;
GO

EXECUTE GetAllEmps;
EXEC GetAllEmps;
GO

-- input parameter
CREATE PROCEDURE GetEmpById @ssn INT
AS
BEGIN
    SELECT * FROM Employees WHERE SSN = @ssn;
END
GO

EXEC GetEmpById 112233;
GO

CREATE PROCEDURE GetEmpsByGender @gender CHAR(1)
AS
    SELECT Fname, Lname, Gender FROM Employees WHERE Gender = @gender;
GO

EXEC GetEmpsByGender 'F';
GO

-- employees of a project by project name
CREATE PROCEDURE GetProjectTeam @pname VARCHAR(50)
AS
BEGIN
    SELECT e.Fname, e.Lname, w.Hours
    FROM Employees e
    JOIN Works_On w ON e.SSN = w.ESSN
    JOIN Projects p ON p.Pnumber = w.Pno
    WHERE p.Pname = @pname
    ORDER BY w.Hours DESC;
END
GO

EXEC GetProjectTeam 'Al Rabwah';
GO

-- check before insert instead of getting a PK error
CREATE PROCEDURE InsertEmp @ssn INT, @fname VARCHAR(20), @lname VARCHAR(20), @dno INT
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Employees WHERE SSN = @ssn)
    BEGIN
        INSERT INTO Employees (SSN, Fname, Lname, Dno) VALUES (@ssn, @fname, @lname, @dno);
        SELECT 'inserted' AS Result;
    END
    ELSE
        SELECT 'duplicated SSN' AS Result;
END
GO

EXEC InsertEmp 888001, 'Wael', 'Gomaa', 20;
EXEC InsertEmp 888001, 'Wael', 'Gomaa', 20;      -- duplicated
GO

-- same idea with TRY CATCH (also catches FK errors)
CREATE PROCEDURE InsertEmp2 @ssn INT, @fname VARCHAR(20), @dno INT
AS
BEGIN TRY
    INSERT INTO Employees (SSN, Fname, Dno) VALUES (@ssn, @fname, @dno);
    SELECT 'inserted' AS Result;
END TRY
BEGIN CATCH
    SELECT 'can not insert: ' + ERROR_MESSAGE() AS Result;
END CATCH
GO

EXEC InsertEmp2 888002, 'Sherif', 99;      -- dept 99 doesn't exist
GO

-- default values + calling by position / by name
CREATE PROCEDURE GetSum @x INT = 10, @y INT = 20
AS
    SELECT @x + @y AS Result;
GO

EXEC GetSum;                 -- 30
EXEC GetSum 3, 11;           -- 14  by position
EXEC GetSum @y = 16, @x = 13;  -- 29  by name
EXEC GetSum 33;              -- 53
GO

-- output parameter
CREATE PROCEDURE GetFullName @ssn INT, @name VARCHAR(41) OUTPUT
AS
    SELECT @name = Fname + ' ' + Lname FROM Employees WHERE SSN = @ssn;
GO

DECLARE @n VARCHAR(41);
EXEC GetFullName 512488, @n OUTPUT;
SELECT @n AS EmpName;
GO

-- many outputs: dept stats
CREATE PROCEDURE GetDeptStats @dno INT, @count INT OUTPUT, @total INT OUTPUT, @maxSal INT OUTPUT
AS
    SELECT @count = COUNT(*), @total = SUM(Salary), @maxSal = MAX(Salary)
    FROM Employees WHERE Dno = @dno;
GO

DECLARE @c INT, @t INT, @m INT;
EXEC GetDeptStats 10, @c OUTPUT, @t OUTPUT, @m OUTPUT;
SELECT @c AS EmpCount, @t AS TotalSalary, @m AS MaxSalary;
GO

-- same parameter used as input and output
CREATE PROCEDURE GetSupervisor @ssn INT OUTPUT, @name VARCHAR(20) OUTPUT
AS
    SELECT @ssn = SuperSSN FROM Employees WHERE SSN = @ssn;
    SELECT @name = Fname FROM Employees WHERE SSN = @ssn;
GO

DECLARE @s INT = 112233, @nm VARCHAR(20);
EXEC GetSupervisor @s OUTPUT, @nm OUTPUT;
SELECT @s AS SupervisorSSN, @nm AS SupervisorName;
GO

-- procedure with a transaction: move employee to another dept + log it
CREATE TABLE Transfer_Log (SSN INT, FromDept INT, ToDept INT, TransferDate DATETIME DEFAULT GETDATE());
GO

CREATE PROCEDURE TransferEmp @ssn INT, @newDno INT
AS
BEGIN
    BEGIN TRY
        BEGIN TRAN;
            DECLARE @old INT;
            SELECT @old = Dno FROM Employees WHERE SSN = @ssn;

            UPDATE Employees SET Dno = @newDno WHERE SSN = @ssn;
            INSERT INTO Transfer_Log (SSN, FromDept, ToDept) VALUES (@ssn, @old, @newDno);
        COMMIT;
        SELECT 'done' AS Result;
    END TRY
    BEGIN CATCH
        ROLLBACK;
        SELECT 'failed: ' + ERROR_MESSAGE() AS Result;
    END CATCH
END
GO

EXEC TransferEmp 888001, 30;
EXEC TransferEmp 888001, 99;      -- fails, nothing changes
SELECT * FROM Transfer_Log;
GO

-- dynamic + encrypted
CREATE PROCEDURE GetColumn @col VARCHAR(30), @tab VARCHAR(30)
WITH ENCRYPTION
AS
    EXECUTE ('SELECT ' + @col + ' FROM ' + @tab);
GO

EXEC GetColumn 'Pname', 'Projects';
EXEC sp_helptext 'GetColumn';      -- encrypted
EXEC sp_helptext 'GetSum';
GO

-- insert the result of a procedure into a table
-- table columns must match what the procedure returns (Fname, Lname, Gender)
CREATE TABLE Women (Fname VARCHAR(20), Lname VARCHAR(20), Gender CHAR(1));
INSERT INTO Women EXEC GetEmpsByGender 'F';
SELECT * FROM Women;
DROP TABLE Women;
GO

-- some built in procedures
EXEC sp_helpconstraint 'Employees';
EXEC sp_help 'Projects';
GO

--------------------------------------------------------------
-- Triggers
-- I'm testing them on a copy so the real Employees table stays clean
--------------------------------------------------------------
SELECT SSN, Fname, Lname, Salary, Dno INTO Emp_Trg FROM Employees;
GO

-- after insert
CREATE TRIGGER trg_Welcome ON Emp_Trg
AFTER INSERT
AS
    SELECT 'Welcome to the company ' + Fname AS Msg FROM inserted;
GO

INSERT INTO Emp_Trg VALUES (999001, 'Bahaa', 'Sultan', 2000, 10);
GO

-- for update = after update, inserted has new values, deleted has old values
CREATE TRIGGER trg_ShowChange ON Emp_Trg
FOR UPDATE
AS
    SELECT d.Fname, d.Salary AS OldSalary, i.Salary AS NewSalary, GETDATE() AS ChangedAt
    FROM inserted i JOIN deleted d ON i.SSN = d.SSN;
GO

UPDATE Emp_Trg SET Salary = Salary + 100 WHERE Dno = 30;
GO

-- only when a specific column is updated
CREATE TRIGGER trg_NameChanged ON Emp_Trg
AFTER UPDATE
AS
    IF UPDATE(Fname)
        SELECT 'name changed from ' + d.Fname + ' to ' + i.Fname AS Msg
        FROM inserted i JOIN deleted d ON i.SSN = d.SSN;
GO

UPDATE Emp_Trg SET Fname = 'Bahaa Eldin' WHERE SSN = 999001;
GO

-- instead of delete: block it
CREATE TRIGGER trg_NoDelete ON Emp_Trg
INSTEAD OF DELETE
AS
    SELECT 'you can not delete employees, ' + SUSER_NAME() AS Msg;
GO

DELETE FROM Emp_Trg WHERE SSN = 999001;
SELECT * FROM Emp_Trg WHERE SSN = 999001;      -- still there
GO

-- disable / enable without dropping
ALTER TABLE Emp_Trg DISABLE TRIGGER trg_NoDelete;
DELETE FROM Emp_Trg WHERE SSN = 999001;        -- works now
ALTER TABLE Emp_Trg ENABLE TRIGGER trg_NoDelete;
GO

-- audit: keep history of salary changes
CREATE TABLE Salary_History
(
    UserName   VARCHAR(50),
    ChangeDate DATETIME,
    SSN        INT,
    OldSalary  INT,
    NewSalary  INT
);
GO

CREATE TRIGGER trg_SalaryAudit ON Emp_Trg
AFTER UPDATE
AS
BEGIN
    IF UPDATE(Salary)
        INSERT INTO Salary_History
        SELECT SUSER_NAME(), GETDATE(), i.SSN, d.Salary, i.Salary
        FROM inserted i JOIN deleted d ON i.SSN = d.SSN;
END
GO

UPDATE Emp_Trg SET Salary = Salary * 1.1 WHERE Dno = 20;
SELECT * FROM Salary_History;
GO

-- no deletes on Friday (rollback undoes the delete)
CREATE TRIGGER trg_NoFridayDelete ON Emp_Trg
AFTER DELETE
AS
    IF FORMAT(GETDATE(), 'dddd', 'en-US') = 'Friday'
    BEGIN
        SELECT 'not allowed on Friday' AS Msg;
        ROLLBACK;
    END
GO

-- read only table: block everything
-- (only one INSTEAD OF trigger per action, so remove trg_NoDelete first)
DROP TRIGGER trg_NoDelete;
GO
CREATE TRIGGER trg_ReadOnly ON Emp_Trg
INSTEAD OF INSERT, UPDATE, DELETE
AS
    SELECT 'table is read only' AS Msg;
GO

UPDATE Emp_Trg SET Salary = 0;          -- blocked
SELECT TOP (3) * FROM Emp_Trg;
GO

-- list triggers on the table
SELECT name, is_disabled, is_instead_of_trigger
FROM sys.triggers WHERE parent_id = OBJECT_ID('Emp_Trg');
GO

DROP TABLE Emp_Trg;       -- drops its triggers too
GO

--------------------------------------------------------------
-- OUTPUT clause (see the affected rows directly)
--------------------------------------------------------------
BEGIN TRAN;
    UPDATE Employees SET Salary = Salary + 250
    OUTPUT inserted.SSN, deleted.Salary AS OldSal, inserted.Salary AS NewSal
    WHERE Dno = 20;

    DELETE FROM Works_On
    OUTPUT GETDATE() AS DeletedAt, deleted.*
    WHERE Pno = 300;

    INSERT INTO Projects
    OUTPUT 'new project added: ' + inserted.Pname
    VALUES (700, 'ERP', 'Smart Village', 'Giza', 10);
ROLLBACK;
GO

--------------------------------------------------------------
-- XML: table -> xml
--------------------------------------------------------------
SELECT SSN, Fname, Lname, Dno FROM Employees FOR XML RAW;
SELECT SSN, Fname, Lname, Dno FROM Employees FOR XML RAW('Employee');
SELECT SSN, Fname, Lname, Dno FROM Employees FOR XML RAW('Employee'), ELEMENTS;
SELECT SSN, Fname, Lname, Dno FROM Employees FOR XML RAW('Employee'), ELEMENTS, ROOT('Employees');
SELECT SSN, Fname, Salary FROM Employees FOR XML RAW('Employee'), ELEMENTS XSINIL, ROOT('Employees');  -- NULL appears

-- AUTO: nested by table (department inside employee)
SELECT Employee.SSN, Employee.Fname, Department.Dname
FROM Employees AS Employee
JOIN Departments AS Department ON Employee.Dno = Department.Dnum
FOR XML AUTO, ELEMENTS, ROOT('Company');

-- PATH: I decide what is attribute (@) and what is element
SELECT SSN     AS "@Id",
       Dno     AS "@Dept",
       Fname   AS "Name/First",
       Lname   AS "Name/Last",
       Address AS "Address"
FROM Employees
FOR XML PATH('Employee'), ROOT('Employees');

-- EXPLICIT: Tag / Parent + Element!Tag!Attribute
SELECT 1 AS Tag, NULL AS Parent,
       SSN   AS [Employee!1!Id],
       Fname AS [Employee!1!FirstName!ELEMENT],
       Lname AS [Employee!1!LastName!ELEMENT]
FROM Employees
ORDER BY SSN
FOR XML EXPLICIT, ROOT('Employees');
GO

--------------------------------------------------------------
-- XML -> table (OPENXML)
--------------------------------------------------------------
DECLARE @doc XML =
'<Employees>
    <Employee Id="555001" Dept="10">
        <Name><First>Hossam</First><Last>Fekry</Last></Name>
        <Address>Giza</Address>
    </Employee>
    <Employee Id="555002" Dept="30">
        <Name><First>Marwa</First><Last>Zaki</Last></Name>
        <Address>Alex</Address>
    </Employee>
</Employees>';

DECLARE @h INT;
EXEC sp_xml_preparedocument @h OUTPUT, @doc;

SELECT *
FROM OPENXML(@h, '/Employees/Employee')
WITH
(
    SSN     INT         '@Id',
    Dno     INT         '@Dept',
    Fname   VARCHAR(20) 'Name/First',
    Lname   VARCHAR(20) 'Name/Last',
    Address VARCHAR(50) 'Address'
);

-- could also insert them directly:
-- INSERT INTO Employees (SSN, Dno, Fname, Lname, Address) SELECT ... FROM OPENXML(...)

EXEC sp_xml_removedocument @h;

-- clean the test rows from this day
DELETE FROM Employees WHERE SSN IN (888001);
