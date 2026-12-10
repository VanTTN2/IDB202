/* IDB201 Lab 5 - sample solution v2.0 (lecturer copy).
   Database: University, after university_sqlserver.sql and lab5_large.sql.
   Part 1 runs top to bottom in one query window (turn on Include Actual
   Execution Plan, Ctrl+M). Part 2 needs two windows (session A and session B):
   the steps are numbered in time order; run each step in the window named in
   the comment.
   Values below were measured on SQL Server 2022 (16.0.4335.5, 2 CPUs) on
   2026-12-10; logical reads may differ slightly on lab PCs, and the details
   are in IDB201_Lab5_Solution_v2.docx.
   v2 change: every create index is followed by go. In v1 the whole of Part 1
   was one batch, and the table hint with (index(ix_student_big_tot_cred))
   failed to compile (error 308) because the index did not exist yet when the
   batch was compiled, so nothing in the batch ran. */
use University;
go
set statistics io on;
go

/* ---------------------------------------------------------------- Part 1 */
-- Task 1.1  no index on name.
-- Plan: Clustered Index Scan. Logical reads: 6,085 = every page of the table.
select ID, dept_name from student_big where name = 'Student 123456';
-- Step 4: data size. Expected: data 48,488 KB = 6,061 pages of 8 KB. The scan's
-- 6,085 logical reads are these leaf pages plus a few index and allocation pages.
exec sp_spaceused 'student_big';
select index_level, page_count
from   sys.dm_db_index_physical_stats(db_id(), object_id('student_big'), 1, null, 'DETAILED');
-- Expected: level 0: 6,061 pages; level 1: 22; level 2: 1 -> height 3.
go

-- Task 1.2  nonclustered index on name.
create index ix_student_big_name on student_big (name);
go
-- Plan: Index Seek (ix_student_big_name) + Key Lookup (clustered), joined by
-- Nested Loops. Logical reads: 6 = 3 (height of the name index) + 3 (one
-- lookup down the clustered index). DSC 15.3: A2/A4 cost h_i + (lookups).
select ID, dept_name from student_big where name = 'Student 123456';
go

-- Task 1.3  Investigate: selectivity.
create index ix_student_big_tot_cred on student_big (tot_cred);
go
-- Number of matching rows for each k (tot_cred = (ID * 37) % 161 is near uniform,
-- 1,242 rows per value). Expected: 1,242; 3,726; 7,452; 13,664; 50,931.
select k.k, count(s.ID) as n_rows
from   (values (0), (2), (5), (10), (40)) k(k)
join   student_big s on s.tot_cred between 0 and k.k
group by k.k
order by k.k;
-- k = 0: Index Seek + Key Lookup, 3,817 logical reads (about 3 per row)
select ID, name, dept_name from student_big where tot_cred between 0 and 0;
-- k = 2, 5, 10, 40: Clustered Index Scan, 6,085 logical reads each
select ID, name, dept_name from student_big where tot_cred between 0 and 2;
select ID, name, dept_name from student_big where tot_cred between 0 and 5;
select ID, name, dept_name from student_big where tot_cred between 0 and 10;
select ID, name, dept_name from student_big where tot_cred between 0 and 40;
-- forced index for k = 40: Index Seek + Key Lookup, 156,076 logical reads,
-- about 26 times the scan.
select ID, name, dept_name from student_big with (index(ix_student_big_tot_cred))
where  tot_cred between 0 and 40;
-- Break-even: about 3 reads per lookup, so the index pays off while
-- 3 x rows < 6,085, i.e. below roughly 2,000 rows (1% of the table).
go

-- Task 1.4  Investigate: join algorithms (logical reads student_big + takes_big).
-- Optimizer's choice: Hash Match (parallel), 6,390 + 7,285.
select s.dept_name, count(*) from student_big s join takes_big t on t.ID = s.ID
where  t.grade = 'F' group by s.dept_name;
-- Nested Loops: 6,390 + about 645,400 (one clustered index seek into takes_big
-- per student: 200,000 seeks of about 3 pages).
select s.dept_name, count(*) from student_big s join takes_big t on t.ID = s.ID
where  t.grade = 'F' group by s.dept_name option (loop join);
-- Merge Join: 6,085 + 7,095, each table read once in clustered key order (no sort).
select s.dept_name, count(*) from student_big s join takes_big t on t.ID = s.ID
where  t.grade = 'F' group by s.dept_name option (merge join);
-- Hash Match: 6,390 + 7,285 (build on one input, probe with the other).
select s.dept_name, count(*) from student_big s join takes_big t on t.ID = s.ID
where  t.grade = 'F' group by s.dept_name option (hash join);
-- Small range: Merge Join of two Clustered Index Seeks, 5 + 5 logical reads.
-- The predicate on s.ID is also applied to t.ID (implied by t.ID = s.ID), so
-- both inputs are short ranges that are already sorted on ID.
select s.dept_name, count(*) from student_big s join takes_big t on t.ID = s.ID
where  t.grade = 'F' and s.ID between 1 and 50 group by s.dept_name;
go

-- clean-up
drop index ix_student_big_name on student_big;
drop index ix_student_big_tot_cred on student_big;
go
set statistics io off;
go

/* ---------------------------------------------------------------- Part 2
   Two windows, A and B, both on University. Start from the original balances
   (rerun lab5_large.sql, or run the reset below in either window):
   update account set balance = 500 where id = 1;
   update account set balance = 300 where id = 2;
   update account set balance = 800 where id = 3;
   delete from account where id > 10;
   Outcomes in the comments were observed with two concurrent sessions on
   SQL Server 2022 (read committed snapshot off, the default).               */

-- Task 2.1 Dirty read (Level 1)
-- (1) A:  begin tran; update account set balance = balance - 100 where id = 1;
-- (2) B:  set transaction isolation level read uncommitted; select balance from account where id = 1;  -- 400, at once
-- (3) A:  rollback;
-- (4) B:  set transaction isolation level read committed;
-- (5) A:  begin tran; update account set balance = balance - 100 where id = 1;
-- (6) B:  select balance from account where id = 1;        -- waits (A holds an X lock on the row) ...
-- (7) A:  rollback;                                        -- ... B returns at once with 500

-- Task 2.2(a) Non-repeatable read at read committed (Level 2)
-- (1) A:  set transaction isolation level read committed; begin tran; select balance from account where id = 3;  -- 800
-- (2) B:  update account set balance = balance + 1 where id = 3;                                                -- runs at once
-- (3) A:  select balance from account where id = 3; commit;                                                     -- 801
-- Task 2.2(b) The same at repeatable read. Reset first:
-- (0) B:  update account set balance = 800 where id = 3;
-- (1) A:  set transaction isolation level repeatable read; begin tran; select balance from account where id = 3; -- 800
-- (2) B:  update account set balance = balance + 1 where id = 3;                                                -- waits
-- (3) A:  select balance from account where id = 3; commit;   -- 800 again; then B's update completes (801)
-- Task 2.2(c) Phantom at repeatable read
-- (1) A:  set transaction isolation level repeatable read; begin tran; select count(*) from account where branch = 'Hanoi';  -- 4
-- (2) B:  insert into account values (11, 'Oanh', 'Hanoi', 100);                                                         -- runs at once
-- (3) A:  select count(*) from account where branch = 'Hanoi'; commit;                                                   -- 5
-- (4) B:  delete from account where id = 11;
-- Task 2.2(d) The same at serializable
-- (1) A:  set transaction isolation level serializable; begin tran; select count(*) from account where branch = 'Hanoi';    -- 4
-- (2) B:  insert into account values (11, 'Oanh', 'Hanoi', 100);   -- waits (key-range lock) ...
-- (3) A:  select count(*) from account where branch = 'Hanoi'; commit;   -- 4 again; ... then B's insert completes
-- (4) B:  delete from account where id = 11;  update account set balance = 800 where id = 3;

-- Task 2.3 Deadlock (Level 2)
-- (1) A:  begin tran; update account set balance = balance + 1 where id = 1;
-- (2) B:  begin tran; update account set balance = balance + 1 where id = 2;
-- (3) A:  update account set balance = balance + 1 where id = 2;     -- waits for B
-- (4) B:  update account set balance = balance + 1 where id = 1;     -- deadlock detected within about 5 s
--         One session (the victim; in the test run it was A) gets error 1205
--         "Transaction (Process ID ..) was deadlocked on lock resources with another
--         process and has been chosen as the deadlock victim. Rerun the transaction."
--         Its transaction is rolled back and its lock released; the other update completes.
-- (5) the surviving session: rollback;   (so that the balances stay unchanged)
--     Wait-for graph at step 4: A -> B (A waits for B's lock on account 2) and
--     B -> A (B waits for A's lock on account 1): a cycle.

-- Task 2.4 Investigate (Level 3): answered in the report; see the solution handout.
--   2.1 at read uncommitted:  w_A(x1) r_B(x1) abort_A              graph A -> B, acyclic; dirty read, not recoverable if B commits first
--   2.2(a) read committed:    r_A(x3) w_B(x3) c_B r_A(x3) c_A        graph A -> B and B -> A: cycle, not conflict serializable
--   2.2(c) repeatable read:   r_A(P) i_B(x11) c_B r_A(P) c_A          P = Hanoi accounts; with the predicate: A -> B and B -> A, cycle (phantom, DSC 18.4)
