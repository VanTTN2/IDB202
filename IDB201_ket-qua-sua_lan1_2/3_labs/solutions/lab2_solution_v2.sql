/* IDB201 Lab 2 - sample solution v2.0 (lecturer copy). Database: University.
   Run on a freshly created University database (university_sqlserver.sql).
   Statements marked "-- expected error" fail on purpose; every one is in its own
   batch, so the script continues. The script removes everything it creates.
   Expected results (checked on SQL Server 2022, 16.0.4335.5) are given in the
   comments and in IDB201_Lab2_Solution_v2.docx. */
use University;
go

/* ===================================================== Level 1 - guided */

-- Task A1: tables club and membership.
-- Requirement -> constraint:
--   system-generated identifier        -> identity primary key
--   unique name                        -> not null + unique
--   optional sponsoring department     -> nullable foreign key, on delete set null
--   founding date, default today       -> default (cast(sysdatetime() as date))
--   maximum size between 5 and 200     -> check
--   many-to-many membership            -> table membership with primary key (ID, club_id)
--   membership disappears with the student or the club -> on delete cascade
--   role in three values, default member -> default + check
--   join date required                 -> not null
drop table if exists membership;
drop table if exists club;
create table club (
    club_id   int identity(1,1) constraint pk_club primary key,
    name      varchar(40) not null constraint uq_club_name unique,
    dept_name varchar(20) null
              constraint fk_club_dept references department (dept_name) on delete set null,
    founded   date not null constraint df_club_founded default (cast(sysdatetime() as date)),
    max_size  int  not null constraint ck_club_max_size check (max_size between 5 and 200)
);
create table membership (
    ID      varchar(5)  not null
            constraint fk_membership_student references student (ID) on delete cascade,
    club_id int         not null
            constraint fk_membership_club references club (club_id) on delete cascade,
    role    varchar(10) not null constraint df_membership_role default 'member'
            constraint ck_membership_role check (role in ('member', 'secretary', 'president')),
    joined  date        not null,
    constraint pk_membership primary key (ID, club_id)
);
go
-- Step 6: all constraints are listed (pk, fk, check, default, unique).
exec sp_help 'membership';
go

/* ============================================== Level 2 - partial hints */

-- Task A2: one club and one membership (both succeed).
insert into club (name, dept_name, max_size) values ('Database Reading Group', 'Comp. Sci.', 20);
insert into membership (ID, club_id, role, joined) values ('S0001', 1, 'president', '2026-09-10');
go
-- Five violations, each of a different constraint.
-- expected error 2627: duplicate primary key (S0001, 1) in pk_membership.
insert into membership (ID, club_id, role, joined) values ('S0001', 1, 'member', '2026-09-11');
go
-- expected error 547: S9999 does not exist in student (foreign key fk_membership_student).
insert into membership (ID, club_id, role, joined) values ('S9999', 1, 'member', '2026-09-11');
go
-- expected error 547: 'treasurer' is not an allowed role (check ck_membership_role).
insert into membership (ID, club_id, role, joined) values ('S0002', 1, 'treasurer', '2026-09-11');
go
-- expected error 2627: the club name already exists (unique uq_club_name).
insert into club (name, dept_name, max_size) values ('Database Reading Group', null, 10);
go
-- expected error 515: joined has no default and does not allow null.
insert into membership (ID, club_id, role) values ('S0002', 1, 'member');
go

-- Task A3: views.
create or alter view cs_students as
    select ID, name, dept_name, tot_cred
    from   student
    where  dept_name = 'Comp. Sci.'
    with check option;
go
create or alter view dept_size (dept_name, n) as
    select dept_name, count(*)
    from   student
    group by dept_name;
go
-- expected error 550: the new row would not be visible through the view
-- (dept_name is not 'Comp. Sci.'), so with check option rejects it.
insert into cs_students (ID, name, dept_name, tot_cred) values ('S0100', 'Test', 'Physics', 0);
go
-- Succeeds: one base table, the row satisfies the view predicate.
insert into cs_students (ID, name, dept_name, tot_cred) values ('S0100', 'Test', 'Comp. Sci.', 0);
select ID, name, dept_name from cs_students where ID = 'S0100';   -- expected: 1 row
go
-- expected error 4406: n is an aggregate (derived) column; there is no base
-- row to which an update of n could be translated (DSC 4.2.4).
update dept_size set n = 0 where dept_name = 'Physics';
go
delete from student where ID = 'S0100';   -- remove the inserted student
go

-- Task A4: cascading deletes, inside a transaction that is rolled back.
begin transaction;
-- Before: expected 1 section, 1 teaches, 2 takes rows (S0001, S0013), 1 prereq row (CS-347 -> CS-315).
select (select count(*) from section where course_id = 'CS-347') as sections,
       (select count(*) from teaches where course_id = 'CS-347') as teaches_rows,
       (select count(*) from takes   where course_id = 'CS-347') as takes_rows,
       (select count(*) from prereq  where course_id = 'CS-347') as prereq_rows;
delete from course where course_id = 'CS-347';
-- After: expected 0, 0, 0, 0. course -> section and prereq.course_id cascade;
-- section -> teaches and takes cascade in turn.
select (select count(*) from section where course_id = 'CS-347') as sections,
       (select count(*) from teaches where course_id = 'CS-347') as teaches_rows,
       (select count(*) from takes   where course_id = 'CS-347') as takes_rows,
       (select count(*) from prereq  where course_id = 'CS-347') as prereq_rows;
rollback transaction;
go
begin transaction;
-- expected error 547: CS-101 is the prerequisite of CS-201 and BI-230. The
-- foreign key prereq.prereq_id has no cascading action (no action), because
-- SQL Server rejects a second cascade path from course to prereq (error 1785);
-- see the comment at the top of university_sqlserver.sql.
delete from course where course_id = 'CS-101';
go
if @@trancount > 0 rollback transaction;
go

/* ============================================= Level 3 - Investigate */

-- Hypothesis: because the typed text is pasted into the SQL text, a quote in
-- the input ends the string literal and the rest of the input is parsed as SQL.
-- An input such as X' or '1'='1 should therefore change the condition and
-- return every student, and an ordinary name with an apostrophe (O'Brien)
-- should break the syntax. With sp_executesql the input is passed as a value
-- of a parameter, so the same inputs should return no rows and cause no error.

-- Attack 1, concatenated query. Expected: the printed SQL is
--   select ID, name from student where name = 'X' or '1'='1'
-- and it returns all 20 students.
declare @name varchar(100) = 'X'' or ''1''=''1';
declare @sql  nvarchar(400) = N'select ID, name from student where name = ''' + @name + N'''';
print @sql;
exec (@sql);
go
-- Attack 1, parameterized query. Expected: 0 rows (no student has that name).
declare @name varchar(100) = 'X'' or ''1''=''1';
exec sp_executesql N'select ID, name from student where name = @n',
                   N'@n varchar(100)', @n = @name;
go
-- Input 2, concatenated query. Expected: the printed SQL is
--   select ID, name from student where name = 'O'Brien'
-- expected error 102 (incorrect syntax near 'Brien') and 105 (unclosed quotation mark).
declare @name varchar(100) = 'O''Brien';
declare @sql  nvarchar(400) = N'select ID, name from student where name = ''' + @name + N'''';
print @sql;
exec (@sql);
go
-- Input 2, parameterized query. Expected: no error, 0 rows.
declare @name varchar(100) = 'O''Brien';
exec sp_executesql N'select ID, name from student where name = @n',
                   N'@n varchar(100)', @n = @name;
go
-- For comparison: escaping quotes by hand. Doubling every quote makes both
-- inputs harmless here (0 rows, no error), but the defense depends on every
-- programmer escaping every input in every query, and it does not cover input
-- used outside a quoted string (for example a number or an object name).
declare @name varchar(100) = 'X'' or ''1''=''1';
declare @sql  nvarchar(400) =
    N'select ID, name from student where name = ''' + replace(@name, '''', '''''') + N'''';
print @sql;
exec (@sql);
go

-- Clean-up: leave the database as it was.
drop view if exists cs_students;
drop view if exists dept_size;
drop table if exists membership;
drop table if exists club;
go
