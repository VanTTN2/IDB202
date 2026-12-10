/* IDB201 Lab 1 - sample solution v2.0 (lecturer copy). Database: University.
   Run on a freshly created University database (university_sqlserver.sql).
   The script runs from top to bottom without errors and leaves the data unchanged.
   Expected results (checked on SQL Server 2022, 16.0.4335.5) are given in the
   comments and in IDB201_Lab1_Solution_v2.docx. */
use University;
go

/* ===================================================== Level 1 - guided */

-- Task A1: instructors earning more than 80,000, highest salary first.
-- Expected: 4 rows - Curie 95,000; Nguyen 92,000; Pham 88,000; Bohr 83,000.
select name, dept_name, salary
from   instructor
where  salary > 80000
order by salary desc;

-- Task A2: sections taught in Fall 2025 with title and instructor.
-- teaches is joined on all four attributes of the section key.
-- Expected: 6 rows (BI-101, CS-101 sec 1 and 2, MA-101, MA-210, PH-101).
select s.course_id, s.sec_id, c.title, i.name
from   section s
join   course c     on c.course_id = s.course_id
join   teaches t    on t.course_id = s.course_id and t.sec_id = s.sec_id
                   and t.semester = s.semester and t.year = s.year
join   instructor i on i.ID = t.ID
where  s.semester = 'Fall' and s.year = 2025
order by s.course_id, s.sec_id;

-- Task A3, step 1: inner join. Expected: 47 rows (one per takes row).
select count(*) as inner_join_rows
from   student st join takes tk on st.ID = tk.ID;

-- Task A3, step 2: left outer join. Expected: 49 rows = 47 + 2 students without courses.
select count(*) as left_outer_join_rows
from   student st left outer join takes tk on st.ID = tk.ID;

-- Task A3, the requested list (all students, with their courses if any).
select st.ID, st.name, tk.course_id, tk.semester, tk.year
from   student st left outer join takes tk on st.ID = tk.ID
order by st.ID, tk.year,
         case tk.semester when 'Winter' then 1 when 'Spring' then 2
                          when 'Summer' then 3 when 'Fall' then 4 end;   -- chronological

-- Task A3, step 3: the students kept only by the outer join.
-- Expected: S0004 (Dung) and S0019 (Yen).
select st.ID, st.name
from   student st left outer join takes tk on st.ID = tk.ID
where  tk.course_id is null;

/* ============================================== Level 2 - partial hints */

-- Task A4: instructors whose salary is unknown.
-- salary = null compares a value with null; the result is unknown for every row
-- (three-valued logic, DSC 3.6), and where keeps only rows for which the
-- predicate is true, so the first query returns no rows.
-- is null is a test that is true or false, never unknown, so it finds I9000 (Dang).
select ID, name from instructor where salary = null;    -- expected: 0 rows
select ID, name from instructor where salary is null;   -- expected: I9000 Dang

-- Task A5: rows of takes, rows with a grade, rows with a null grade.
-- count(*) counts rows; count(grade) counts only the non-null values of grade
-- (aggregates other than count(*) ignore nulls, DSC 3.7.4). Their difference
-- is therefore the number of null grades.
-- Expected: 47, 39, 8.
select count(*)                as all_rows,
       count(grade)            as graded,
       count(*) - count(grade) as null_grades
from   takes;

-- Task B1: departments whose average instructor salary exceeds 70,000.
-- avg ignores I9000's null salary, so Biology's average is 72,000 (one value).
-- Comp. Sci. averages exactly 70,000 and is excluded by >.
-- Expected: Biology 72,000; Mathematics 74,500; Physics 89,000.
select dept_name, avg(salary) as avg_salary
from   instructor
group by dept_name
having avg(salary) > 70000
order by dept_name;

-- Task B2: number of students per department, 0 included.
-- department is the preserved side; count(s.ID) counts matches only, so an
-- unmatched department (padded with null) gives 0, whereas count(*) would give 1.
-- Expected: Biology 3, Comp. Sci. 8, Economics 3, Mathematics 3, Philosophy 0, Physics 3.
select d.dept_name, count(s.ID) as n_students
from   department d left outer join student s on s.dept_name = d.dept_name
group by d.dept_name
order by d.dept_name;

-- Task B3: courses offered in Fall 2025 or Spring 2026 (expected: 10 courses).
select course_id from section where semester = 'Fall'   and year = 2025
union
select course_id from section where semester = 'Spring' and year = 2026;
-- in both semesters (expected: CS-101)
select course_id from section where semester = 'Fall'   and year = 2025
intersect
select course_id from section where semester = 'Spring' and year = 2026;
-- in Fall 2025 but not Spring 2026 (expected: BI-101, MA-101, MA-210, PH-101)
select course_id from section where semester = 'Fall'   and year = 2025
except
select course_id from section where semester = 'Spring' and year = 2026;

-- Task B4: students who have taken every Mathematics course (division).
-- "No Mathematics course that s has not taken" (DSC 3.8.3).
-- Expected: S0005 (Giang), who took MA-101, MA-201 and MA-210.
select s.ID, s.name
from   student s
where  not exists (select c.course_id from course c where c.dept_name = 'Mathematics'
                   except
                   select t.course_id from takes t where t.ID = s.ID);

/* ============================================= Level 3 - Investigate */

-- Hypothesis (written before running the queries; the data of Biology was
-- inspected first, as the hint suggests): Biology contains an instructor with a
-- null salary (I9000). F1 (> all) compares with that null and is never true,
-- so it returns no rows; F2 uses max, which ignores the null, and returns the
-- instructors above 72,000; F3 (not exists) also returns them and, in addition,
-- I9000 itself, because no comparison with a null salary is true.
-- Prediction: F1 0 rows, F2 6 rows, F3 7 rows - the three are NOT equivalent.

-- Inspect Biology first (expected: Mendel 72,000 and Dang null).
select ID, name, salary from instructor where dept_name = 'Biology';

-- F1: > all. Expected: 0 rows.
select name, salary from instructor
where  salary > all (select salary from instructor where dept_name = 'Biology');

-- F2: > max. Expected: 6 rows - Nguyen, Tran, Pham, Curie, Bohr, Keynes.
select name, salary from instructor
where  salary > (select max(salary) from instructor where dept_name = 'Biology');

-- F3: not exists. Expected: 7 rows - the 6 rows of F2 and Dang (null salary).
select i.name, i.salary from instructor i
where  not exists (select * from instructor b
                   where b.dept_name = 'Biology' and b.salary >= i.salary);

-- Step 5: a data change under which the three formulations agree.
-- Give I9000 a known salary inside a transaction that is rolled back.
-- Expected inside the transaction: F1 = F2 = F3 = 6 rows.
begin transaction;
update instructor set salary = 50000 where ID = 'I9000';
select 'F1' as formulation, count(*) as n_rows from instructor
where  salary > all (select salary from instructor where dept_name = 'Biology')
union all
select 'F2', count(*) from instructor
where  salary > (select max(salary) from instructor where dept_name = 'Biology')
union all
select 'F3', count(*) from instructor i
where  not exists (select * from instructor b
                   where b.dept_name = 'Biology' and b.salary >= i.salary);
rollback transaction;

-- After the rollback I9000 has a null salary again (expected: 1 row).
select ID, name, salary from instructor where ID = 'I9000' and salary is null;
go
