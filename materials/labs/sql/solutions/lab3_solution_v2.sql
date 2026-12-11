/* IDB201 Lab 3 - sample solution v2.0 (lecturer copy). Database: University.
   Checked on 2026-12-11 on SQL Server 2022 (16.0.4335.5, Developer, Docker)
   against a freshly created University database.
   Results (details in IDB201_Lab3_Solution_v2.docx):
   - 1.1 grade_points: 3.3 / NULL / NULL; GPA S0001 3.785714, S0003 1.350000
   - 1.2 transcript('S0001'): 6 rows, 2 with NULL grade, in chronological order
   - 1.3 success, then 50001-50004 raised; 50005 SKIPPED (largest section has
     7 registrations, smallest classroom holds 25)
   - 2.1 tot_cred S0001 32 -> 35, S0013 40 -> 43, restored after rollback
   - 2.2 four audit rows: I3001, I3002 (Physics +5%), I9000 NULL -> 50000,
     I9000 50000 -> NULL
   - Level 3 (lab3_scale.sql rerun for each size, then exec dbo.lab3_measure),
     run 2 (ms): 1,000: cursor 228.1 / set 4.1 (56.0x);
     10,000: 1,820.2 / 24.6 (73.9x); 100,000: 17,549.9 / 248.4 (70.7x);
     mismatch_count 0 at every size. Absolute times vary by machine. */
use University;
go
-- Task 1.1 scalar function and GPA
create or alter function dbo.grade_points (@grade varchar(2))
returns numeric(3,1)
as
begin
    return case @grade
        when 'A' then 4.0 when 'A-' then 3.7 when 'B+' then 3.3 when 'B' then 3.0
        when 'B-' then 2.7 when 'C+' then 2.3 when 'C' then 2.0 when 'C-' then 1.7
        when 'F' then 0.0 else null end;
end;
go
select dbo.grade_points('B+') as valid_grade, dbo.grade_points(null) as null_grade,
       dbo.grade_points('X') as unknown_grade;
go
-- Task 1.2 inline table-valued function
create or alter function dbo.transcript (@ID varchar(5))
returns table
as
return (
    select t.course_id, c.title, t.semester, t.year, c.credits, t.grade,
           dbo.grade_points(t.grade) as points
    from   takes t join course c on c.course_id = t.course_id
    where  t.ID = @ID
);
go
select * from dbo.transcript('S0001')
order by year, case semester when 'Winter' then 1 when 'Spring' then 2
                            when 'Summer' then 3 when 'Fall' then 4 end;   -- chronological
select ID, sum(dbo.grade_points(grade) * c.credits) / sum(c.credits) as gpa
from   takes t join course c on c.course_id = t.course_id
where  dbo.grade_points(grade) is not null
group by ID having ID in ('S0001', 'S0003');
go
-- Task 1.3 stored procedure
create or alter procedure dbo.register_student
    @ID varchar(5), @course_id varchar(8), @sec_id varchar(8),
    @semester varchar(6), @year numeric(4,0)
as
begin
    set nocount on;
    begin try
        begin transaction;
        if not exists (select * from student where ID = @ID)
            throw 50001, 'Unknown student.', 1;
        if not exists (select * from section where course_id = @course_id and sec_id = @sec_id
                       and semester = @semester and year = @year)
            throw 50002, 'Unknown section.', 1;
        if exists (select * from takes where ID = @ID and course_id = @course_id
                   and sec_id = @sec_id and semester = @semester and year = @year)
            throw 50003, 'Already registered.', 1;
        if exists (select p.prereq_id from prereq p where p.course_id = @course_id
                   and not exists (select * from takes t where t.ID = @ID
                                   and t.course_id = p.prereq_id
                                   and t.grade is not null and t.grade <> 'F'))
            throw 50004, 'Prerequisite not satisfied.', 1;
        if (select count(*) from takes where course_id = @course_id and sec_id = @sec_id
            and semester = @semester and year = @year)
           >= (select r.capacity from section s join classroom r
               on r.building = s.building and r.room_number = s.room_number
               where s.course_id = @course_id and s.sec_id = @sec_id
               and s.semester = @semester and s.year = @year)
            throw 50005, 'Section is full.', 1;
        insert into takes (ID, course_id, sec_id, semester, year, grade) values (@ID, @course_id, @sec_id, @semester, @year, null);
        commit transaction;
    end try
    begin catch
        if @@trancount > 0 rollback transaction;
        throw;
    end catch
end;
go
-- Task 1.3 tests: run on the original sample database, without an outer transaction.
-- Expected errors are caught and checked so the script can continue.
if exists (select 1 from takes where ID='S0003' and course_id='CS-201'
           and sec_id='1' and semester='Spring' and year=2026)
    throw 51000, 'Test requires the original sample data.', 1;
exec dbo.register_student 'S0003', 'CS-201', '1', 'Spring', 2026;
select * from takes where ID='S0003' and course_id='CS-201'
    and sec_id='1' and semester='Spring' and year=2026;
begin try
    -- expected error 50001
    exec dbo.register_student 'XXXXX', 'CS-201', '1', 'Spring', 2026;
    throw 51000, 'Expected error 50001 was not raised.', 1;
end try
begin catch
    if error_number() <> 50001 throw;
    select error_number() as expected_error, error_message() as message;
end catch;
begin try
    -- expected error 50002
    exec dbo.register_student 'S0003', 'XXXXX', '1', 'Spring', 2026;
    throw 51000, 'Expected error 50002 was not raised.', 1;
end try
begin catch
    if error_number() <> 50002 throw;
    select error_number() as expected_error, error_message() as message;
end catch;
begin try
    -- expected error 50003
    exec dbo.register_student 'S0003', 'CS-201', '1', 'Spring', 2026;
    throw 51000, 'Expected error 50003 was not raised.', 1;
end try
begin catch
    if error_number() <> 50003 throw;
    select error_number() as expected_error, error_message() as message;
end catch;
begin try
    -- expected error 50004
    exec dbo.register_student 'S0004', 'CS-315', '1', 'Fall', 2026;
    throw 51000, 'Expected error 50004 was not raised.', 1;
end try
begin catch
    if error_number() <> 50004 throw;
    select error_number() as expected_error, error_message() as message;
end catch;
delete from takes where ID='S0003' and course_id='CS-201'
    and sec_id='1' and semester='Spring' and year=2026;
-- 50005: find a full section and an eligible, unregistered student.
-- If no such pair exists, report SKIPPED (the lab allows sample-data limits).
declare @sid varchar(5), @cid varchar(8), @sec varchar(8),
        @sem varchar(6), @yr numeric(4,0);
select top (1) @sid=st.ID, @cid=s.course_id, @sec=s.sec_id,
       @sem=s.semester, @yr=s.year
from student st cross join section s
join classroom r on r.building=s.building and r.room_number=s.room_number
where (select count(*) from takes t where t.course_id=s.course_id
       and t.sec_id=s.sec_id and t.semester=s.semester and t.year=s.year) >= r.capacity
and not exists (select 1 from takes t where t.ID=st.ID and t.course_id=s.course_id
       and t.sec_id=s.sec_id and t.semester=s.semester and t.year=s.year)
and not exists (select 1 from prereq p where p.course_id=s.course_id
       and not exists (select 1 from takes t where t.ID=st.ID
           and t.course_id=p.prereq_id and t.grade is not null and t.grade<>'F'));
if @sid is null
    select 'SKIPPED 50005: no eligible student/full section pair' as test_status;
else
begin
    begin try
        -- expected error 50005
        exec dbo.register_student @sid, @cid, @sec, @sem, @yr;
        throw 51000, 'Expected error 50005 was not raised.', 1;
    end try
    begin catch
        if error_number() <> 50005 throw;
        select error_number() as expected_error, error_message() as message;
    end catch;
end;
go
-- Task 2.1 trigger maintaining tot_cred
create or alter trigger dbo.credits_earned on takes
after update
as
begin
    set nocount on;
    update s
    set    tot_cred = s.tot_cred + x.earned
    from   student s
    join  (select i.ID, sum(c.credits) as earned
           from   inserted i
           join   deleted d on d.ID = i.ID and d.course_id = i.course_id and d.sec_id = i.sec_id
                           and d.semester = i.semester and d.year = i.year
           join   course c on c.course_id = i.course_id
           where  i.grade is not null and i.grade <> 'F'
             and (d.grade is null or d.grade = 'F')
           group by i.ID) x on x.ID = s.ID;
end;
go
begin transaction;
select ID, tot_cred from student where ID in ('S0001', 'S0013');
update takes set grade='A' where course_id='CS-347' and semester='Fall' and year=2026;
select ID, tot_cred from student where ID in ('S0001', 'S0013'); -- expected +3 each
rollback transaction;
select ID, tot_cred from student where ID in ('S0001', 'S0013'); -- restored
go
-- Task 2.2 audit trigger
drop table if exists salary_audit;
create table salary_audit (
    audit_id   int identity primary key,
    ID         varchar(5) not null,
    old_salary numeric(8,2) null,
    new_salary numeric(8,2) null,
    changed_by sysname not null default suser_sname(),
    changed_at datetime2 not null default sysdatetime()
);
go
create or alter trigger dbo.salary_audit_trg on instructor
after update
as
begin
    set nocount on;
    if update(salary)
        insert into salary_audit (ID, old_salary, new_salary)
        select i.ID, d.salary, i.salary
        from   inserted i join deleted d on d.ID = i.ID
        where  i.salary <> d.salary
           or (i.salary is null and d.salary is not null)
           or (i.salary is not null and d.salary is null);
end;
go
begin transaction;
update instructor set salary = salary * 1.05 where dept_name = 'Physics';
update instructor set salary = 50000 where ID = 'I9000';
update instructor set salary=salary where ID='I9000'; -- no change
update instructor set salary=null where ID='I9000'; -- value to NULL
update instructor set salary=null where ID='I9000'; -- no change
select * from salary_audit order by audit_id;
rollback transaction;
go
/* ============================================= Level 3 - Investigate
   Task: recompute tot_cred of every student as the sum of credits of the
   courses passed. As the lab asks, the test data come from lab3_scale.sql:

     1. open lab3_scale.sql, set @n = 1000 and run it;
     2. run  exec dbo.lab3_measure;     (two runs of both solutions at this size)
     3. repeat steps 1-2 with @n = 10000 and @n = 100000;
     4. run the report query at the end of this section.

   dbo.lab3_measure times the cursor solution and the set-based solution on the
   current stu_x and takes_x, twice, checks that both give the same tot_cred
   values, and appends the times to the table lab3_measurements.
   Run it in autocommit mode (no open transaction), on a lab database.     */
-- kept across runs of this script; drop it by hand to start a new series
if object_id('dbo.lab3_measurements') is null
create table lab3_measurements (
    students       int            not null,
    run_no         int            not null,
    cursor_ms      decimal(19,3)  not null,
    set_based_ms   decimal(19,3)  not null,
    mismatch_count int            not null,
    measured_at    datetime2      not null default sysdatetime()
);
go
create or alter procedure dbo.lab3_measure @runs int = 2
as
begin
    set nocount on;
    if @@trancount <> 0 throw 51001, 'Run the measurement without an open transaction.', 1;
    if object_id('dbo.stu_x') is null or object_id('dbo.takes_x') is null
        throw 51003, 'Run lab3_scale.sql first.', 1;
    declare @n int = (select count(*) from stu_x), @run int = 1, @id int, @c int,
            @t0 datetime2, @t1 datetime2, @cursor_ms decimal(19,3),
            @set_ms decimal(19,3), @mismatch int;
    while @run <= @runs
    begin
        -- cursor solution: one aggregate query and one update per student
        update stu_x set tot_cred = 0;
        set @t0 = sysdatetime();
        declare cur cursor local fast_forward for select ID from stu_x;
        open cur;
        fetch next from cur into @id;
        while @@fetch_status = 0
        begin
            select @c = coalesce(sum(credits), 0) from takes_x
            where  ID = @id and grade is not null and grade <> 'F';
            update stu_x set tot_cred = @c where ID = @id;
            fetch next from cur into @id;
        end;
        close cur; deallocate cur;
        set @t1 = sysdatetime();
        set @cursor_ms = datediff_big(microsecond, @t0, @t1) / 1000.0;
        drop table if exists #cursor_result;
        select ID, tot_cred into #cursor_result from stu_x;

        -- set-based solution: one update statement
        update stu_x set tot_cred = 0;
        set @t0 = sysdatetime();
        update s set tot_cred = coalesce(x.c, 0)
        from   stu_x s
        left join (select ID, sum(credits) as c from takes_x
                   where grade is not null and grade <> 'F'
                   group by ID) x on x.ID = s.ID;
        set @t1 = sysdatetime();
        set @set_ms = datediff_big(microsecond, @t0, @t1) / 1000.0;

        -- equality check of the two results
        select @mismatch = count(*)
        from   stu_x s full join #cursor_result c on s.ID = c.ID
        where  s.ID is null or c.ID is null or s.tot_cred <> c.tot_cred;
        insert into lab3_measurements (students, run_no, cursor_ms, set_based_ms, mismatch_count)
        values (@n, @run, @cursor_ms, @set_ms, @mismatch);
        if @mismatch <> 0 throw 51002, 'Cursor and set-based results differ.', 1;
        set @run += 1;
    end;
end;
go
-- The measurements are taken by steps 1-3 above, not by this script, so the
-- script runs from top to bottom without errors on a fresh database.
if not exists (select * from lab3_measurements)
    print 'Level 3: run lab3_scale.sql with @n = 1000, 10000 and 100000, and exec dbo.lab3_measure after each run.';
go
-- Report: all runs, then the second run of each size with the speedup.
select students, run_no, cursor_ms, set_based_ms, mismatch_count
from   lab3_measurements order by students, run_no;
select students, cursor_ms, set_based_ms, mismatch_count,
       cast(cursor_ms / nullif(set_based_ms, 0) as decimal(19,2)) as speedup
from   lab3_measurements where run_no = 2 order by students;
go
