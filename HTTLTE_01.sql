/*
How to Think Like the SQL Server Engine: Part 1, the Clustered Index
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
/* And we're going to start with no nonclustered indexes. This stored procedure
is included with the StackOverflow2010 database, but if you don't have it, you
can get it from here: https://www.brentozar.com/go/dropindexes
*/
DropIndexes;
GO


/* If you want to get the exact same query plan costs and parallelism operators
that I'm getting, you may also need to set your database to the latest compat
level, and set your CTFP and MAXDOP settings to their defaults.

If you don't know what these terms mean, just skip this section - that's why
it's commented out - it's totally optional, just for the geeks in the room that
want to get the exact same screenshots I'm getting.

USE [master]
GO
ALTER DATABASE [StackOverflow2010] SET COMPATIBILITY_LEVEL = 150
GO
EXEC sys.sp_configure N'cost threshold for parallelism', N'5'
GO
EXEC sys.sp_configure N'max degree of parallelism', N'0'
GO
RECONFIGURE
GO
USE StackOverflow2010;
GO
*/


SET STATISTICS IO ON;
GO
SELECT Id
FROM dbo.Users;
GO


SELECT Id
FROM dbo.Users
WHERE LastAccessDate > '2014/07/01';
GO

SELECT Id
FROM dbo.Users
WHERE LastAccessDate > '2014/07/01'
ORDER BY LastAccessDate;
GO


SELECT *
FROM dbo.Users
WHERE LastAccessDate > '2014/07/01'
ORDER BY LastAccessDate;
GO



SELECT *
FROM dbo.Users
WHERE LastAccessDate > '2014/07/01'
ORDER BY LastAccessDate;
GO 100