/*
How to Think Like the SQL Server Engine: Part 2, Nonclustered Indexes
Video, slides, scripts: https://www.brentozar.com/go/engine

License: Creative Commons Attribution-ShareAlike 3.0 Unported (CC BY-SA 3.0)
More info: https://creativecommons.org/licenses/by-sa/3.0/
 
You are free to:
* Share - copy and redistribute the material in any medium or format
* Adapt - remix, transform, and build upon the material for any purpose, even 
  commercially
 
Under the following terms:
* Attribution - You must give appropriate credit, provide a link to the license,
  and indicate if changes were made.
* ShareAlike - If you remix, transform, or build upon the material, you must
  distribute your contributions under the same license as the original.
*/



/* Doorstop */
RAISERROR(N'Did you mean to run the whole thing?', 20, 1) WITH LOG;
GO



/* This class is based on the Stack Overflow public data dump. You can
download any size/version of it below. I'll be using the 10GB "small" version
to make my index creations go quickly:
https://www.brentozar.com/go/querystack
*/
USE StackOverflow2010;
GO


CREATE INDEX IX_LastAccessDate_Id ON dbo.Users(LastAccessDate, Id);
GO

SELECT Id
FROM dbo.Users
WHERE LastAccessDate > '2014/07/01'
ORDER BY LastAccessDate;
GO


SET STATISTICS TIME, IO ON;
/* Back to back comparison of indexes */
SELECT Id
FROM dbo.Users WITH (INDEX = 1)
WHERE LastAccessDate > '2014/07/01'
ORDER BY LastAccessDate;

SELECT Id
FROM dbo.Users
WHERE LastAccessDate > '2014/07/01'
ORDER BY LastAccessDate;
GO


SELECT Id
FROM dbo.Users
WHERE LastAccessDate > '1800/01/01'
ORDER BY LastAccessDate;
GO