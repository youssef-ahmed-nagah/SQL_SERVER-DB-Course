/*
  Day 10 - Cursors, Backup & Restore, SQL Agent job, Identity insert, insert types,
           BULK INSERT, Snapshot, SQL CLR
  uses CompanyDB + a test DB for backups
  NOTE: folder D:\SQLData must exist (same one from day 6)
*/
USE CompanyDB;
GO

--------------------------------------------------------------
-- Cursors (row by row)
-- declare -> open -> fetch -> loop on @@FETCH_STATUS -> close -> deallocate
--------------------------------------------------------------

-- 1) print every employee
DECLARE emp_cursor CURSOR FOR
    SELECT SSN, Fname, Lname FROM Employees ORDER BY SSN
FOR READ ONLY;

DECLARE @ssn INT, @fname VARCHAR(20), @lname VARCHAR(20);

OPEN emp_cursor;
FETCH NEXT FROM emp_cursor INTO @ssn, @fname, @lname;

WHILE @@FETCH_STATUS = 0
BEGIN
    PRINT CONCAT(@ssn, ' - ', @fname, ' ', @lname);
    FETCH NEXT FROM emp_cursor INTO @ssn, @fname, @lname;
END

CLOSE emp_cursor;
DEALLOCATE emp_cursor;
GO

-- 2) all names in one string separated by comma
DECLARE name_cursor CURSOR FOR
    SELECT Fname FROM Employees WHERE Fname IS NOT NULL
FOR READ ONLY;

DECLARE @name VARCHAR(20), @all VARCHAR(MAX) = '';

OPEN name_cursor;
FETCH name_cursor INTO @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF @all = ''
        SET @all = @name;
    ELSE
        SET @all = @all + ', ' + @name;
    FETCH name_cursor INTO @name;
END
CLOSE name_cursor;
DEALLOCATE name_cursor;

SELECT @all AS AllNames;

-- (same result without cursor)
SELECT STRING_AGG(Fname, ', ') AS AllNames FROM Employees;
GO

-- 3) update with cursor: < 2000 gets 20%, else 10%
BEGIN TRAN;

DECLARE sal_cursor CURSOR FOR
    SELECT Salary FROM Employees WHERE Salary IS NOT NULL
FOR UPDATE OF Salary;

DECLARE @sal INT;

OPEN sal_cursor;
FETCH NEXT FROM sal_cursor INTO @sal;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF @sal < 2000
        UPDATE Employees SET Salary = @sal * 1.20 WHERE CURRENT OF sal_cursor;
    ELSE
        UPDATE Employees SET Salary = @sal * 1.10 WHERE CURRENT OF sal_cursor;

    FETCH NEXT FROM sal_cursor INTO @sal;
END
CLOSE sal_cursor;
DEALLOCATE sal_cursor;

SELECT Fname, Salary FROM Employees;
ROLLBACK;       -- only testing
GO

-- 4) using the previous row: how many times a female comes right after a male (by salary)
DECLARE g_cursor CURSOR FOR
    SELECT Gender FROM Employees WHERE Salary IS NOT NULL ORDER BY Salary
FOR READ ONLY;

DECLARE @cur CHAR(1), @prev CHAR(1) = '', @cnt INT = 0;

OPEN g_cursor;
FETCH NEXT FROM g_cursor INTO @cur;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF @prev = 'M' AND @cur = 'F'
        SET @cnt += 1;
    SET @prev = @cur;
    FETCH NEXT FROM g_cursor INTO @cur;
END
CLOSE g_cursor;
DEALLOCATE g_cursor;

SELECT @cnt AS FemaleAfterMale;
GO

--------------------------------------------------------------
-- Identity + IDENTITY_INSERT
--------------------------------------------------------------
CREATE TABLE Courses
(
    CourseId INT IDENTITY(1, 1) PRIMARY KEY,
    Name     VARCHAR(30)
);

INSERT INTO Courses VALUES ('SQL'), ('C#'), ('Python'), ('HTML'), ('CSS'), ('JS'), ('React'), ('Node'), ('Git'), ('Linux');
DELETE FROM Courses WHERE CourseId BETWEEN 5 AND 9;
SELECT * FROM Courses;                 -- 1,2,3,4,10 (gap)

INSERT INTO Courses VALUES ('Docker');  -- takes 11 not 5

-- fill the gap manually
SET IDENTITY_INSERT Courses ON;
INSERT INTO Courses (CourseId, Name) VALUES (5, 'CSS');   -- column list is required here
SET IDENTITY_INSERT Courses OFF;

SELECT * FROM Courses;
GO

--------------------------------------------------------------
-- types of insert
--------------------------------------------------------------
CREATE TABLE Staff (Id INT, Name VARCHAR(30), Age INT);
GO

INSERT INTO Staff VALUES (1, 'Ahmed', 30);                               -- simple
INSERT INTO Staff VALUES (2, 'Omar', 25), (3, 'Sara', 28), (4, 'Ali', 32); -- constructor

INSERT INTO Staff (Id, Name, Age)                                         -- from select
SELECT SSN, Fname, DATEDIFF(YEAR, BirthDate, GETDATE())
FROM Employees WHERE Dno = 20;
GO

CREATE PROCEDURE GetSalesStaff
AS
    SELECT SSN, Fname, DATEDIFF(YEAR, BirthDate, GETDATE()) FROM Employees WHERE Dno = 30;
GO

INSERT INTO Staff EXEC GetSalesStaff;                                     -- from execute

/* BULK INSERT from a text file
   create D:\SQLData\staff.txt with this content (first line is header):
   Id,Name,Age
   222,Hamdy,21
   333,Rasha,23
   444,Amr,24
*/
BULK INSERT Staff
FROM 'D:\SQLData\staff.txt'
WITH
(
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    FIRSTROW = 2
);

SELECT * FROM Staff;
GO

--------------------------------------------------------------
-- Backup & Restore (test DB so I don't break CompanyDB)
--------------------------------------------------------------
USE master;
GO
CREATE DATABASE BackupTest;
GO
ALTER DATABASE BackupTest SET RECOVERY FULL;     -- needed for log backups
GO
USE BackupTest;
GO
CREATE TABLE TestTable (Id INT PRIMARY KEY, Data VARCHAR(20));
INSERT INTO TestTable VALUES (1, 'Row 1'), (2, 'Row 2'), (3, 'Row 3'), (4, 'Row 4'), (5, 'Row 5');

-- full (everything until now: 5 rows)
BACKUP DATABASE BackupTest TO DISK = 'D:\SQLData\BackupTest_Full.bak' WITH INIT;

INSERT INTO TestTable VALUES (6, 'Row 6'), (7, 'Row 7'), (8, 'Row 8'), (9, 'Row 9');

-- differential (changes since last full: rows 6-9)
BACKUP DATABASE BackupTest TO DISK = 'D:\SQLData\BackupTest_Diff.bak' WITH DIFFERENTIAL, INIT;

INSERT INTO TestTable VALUES (10, 'Row 10');

-- transaction log (since last backup: row 10)
BACKUP LOG BackupTest TO DISK = 'D:\SQLData\BackupTest_Log.trn' WITH INIT;
GO

-- what is inside a backup file
RESTORE HEADERONLY FROM DISK = 'D:\SQLData\BackupTest_Diff.bak';
GO

-- someone deleted everything...
USE master;
GO
DROP DATABASE BackupTest;
GO

-- restore: full -> diff (NORECOVERY means more files are coming)
RESTORE DATABASE BackupTest FROM DISK = 'D:\SQLData\BackupTest_Full.bak' WITH NORECOVERY;
RESTORE DATABASE BackupTest FROM DISK = 'D:\SQLData\BackupTest_Diff.bak' WITH NORECOVERY;
RESTORE LOG      BackupTest FROM DISK = 'D:\SQLData\BackupTest_Log.trn'  WITH RECOVERY;
-- to stop at a time: RESTORE LOG ... WITH STOPAT = '2024-03-17 16:00', RECOVERY;
GO

SELECT * FROM BackupTest.dbo.TestTable;    -- 10 rows back
GO

-- restore only full + diff -> 9 rows
RESTORE DATABASE BackupTest FROM DISK = 'D:\SQLData\BackupTest_Full.bak' WITH NORECOVERY, REPLACE;
RESTORE DATABASE BackupTest FROM DISK = 'D:\SQLData\BackupTest_Diff.bak' WITH RECOVERY;
GO

SELECT * FROM BackupTest.dbo.TestTable;
GO

-- full backup of CompanyDB too
BACKUP DATABASE CompanyDB TO DISK = 'D:\SQLData\CompanyDB.bak' WITH INIT;
GO

--------------------------------------------------------------
-- SQL Agent job: daily backup at 12 PM
-- (agent service must be running, Express edition doesn't have it)
-- same thing can be done from SSMS: SQL Server Agent > Jobs > New Job
--------------------------------------------------------------
USE msdb;
GO
EXEC sp_add_job         @job_name = 'Daily CompanyDB Backup';
EXEC sp_add_jobstep     @job_name = 'Daily CompanyDB Backup',
                        @step_name = 'Full backup',
                        @subsystem = 'TSQL',
                        @command = 'BACKUP DATABASE CompanyDB TO DISK = ''D:\SQLData\CompanyDB_Daily.bak'' WITH INIT;';
EXEC sp_add_schedule    @schedule_name = 'Every day 12 PM',
                        @freq_type = 4,              -- daily
                        @freq_interval = 1,
                        @active_start_time = 120000; -- 12:00:00
EXEC sp_attach_schedule @job_name = 'Daily CompanyDB Backup', @schedule_name = 'Every day 12 PM';
EXEC sp_add_jobserver   @job_name = 'Daily CompanyDB Backup';
GO

-- run it now instead of waiting
-- EXEC msdb.dbo.sp_start_job 'Daily CompanyDB Backup';
GO

--------------------------------------------------------------
-- Snapshot (read only copy of the DB at a moment)
--------------------------------------------------------------
USE master;
GO
-- NAME is the logical name of CompanyDB data file (check sys.database_files)
CREATE DATABASE CompanyDB_Snap
ON (NAME = 'CompanyDB', FILENAME = 'D:\SQLData\CompanyDB_Snap.ss')
AS SNAPSHOT OF CompanyDB;
GO

-- mistake happens in the real DB
DELETE FROM CompanyDB.dbo.Works_On WHERE Pno = 100;

SELECT COUNT(*) AS RowsNow      FROM CompanyDB.dbo.Works_On;
SELECT COUNT(*) AS RowsInSnap   FROM CompanyDB_Snap.dbo.Works_On;    -- old data still here

-- go back to the snapshot (close other connections on CompanyDB first)
RESTORE DATABASE CompanyDB FROM DATABASE_SNAPSHOT = 'CompanyDB_Snap';
GO

SELECT COUNT(*) AS RowsAfterRestore FROM CompanyDB.dbo.Works_On;

DROP DATABASE CompanyDB_Snap;
GO

--------------------------------------------------------------
-- SQL CLR (function written in C#)
--------------------------------------------------------------
EXEC sp_configure 'clr enabled', 1;
RECONFIGURE;
GO

/*
  Visual Studio -> SQL Server Database Project -> Add New Item -> SQL CLR C# User Defined Function

  using System.Data.SqlTypes;
  using Microsoft.SqlServer.Server;

  public partial class UserDefinedFunctions
  {
      [SqlFunction]
      public static SqlInt32 SumTwoIntegers(SqlInt32 x, SqlInt32 y)
      {
          return x + y;
      }
  }

  then Publish to CompanyDB (right click project > Publish), or build the dll and:

  CREATE ASSEMBLY MyClrLib FROM 'D:\SQLData\MyClrLib.dll' WITH PERMISSION_SET = SAFE;
  GO
  CREATE FUNCTION dbo.SumTwoIntegers (@x INT, @y INT) RETURNS INT
  AS EXTERNAL NAME MyClrLib.UserDefinedFunctions.SumTwoIntegers;
  GO
  SELECT dbo.SumTwoIntegers(5, 7);
*/
