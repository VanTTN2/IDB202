/* IDB201 Lab 4 - sample solution v2.0 (lecturer copy): clinic database.
   Creates (or recreates) the database Clinic. Statements marked
   "-- expected error" fail on purpose; each is in its own batch.
   quoted_identifier must be on for the filtered unique index; SSMS sets it by
   default, sqlcmd needs -I or the set statement below.
   Expected results (checked on SQL Server 2022, 16.0.4335.5) are given in the
   comments and in IDB201_Lab4_Solution_v2.docx. */
set quoted_identifier on;
go
use master;
go
if db_id(N'Clinic') is not null
begin
    alter database Clinic set single_user with rollback immediate;
    drop database Clinic;
end
go
create database Clinic;
go
use Clinic;
go

/* ===================================== Task 4.3 - implementation of 4.2 */

-- department(dept_code, name, floor, head_id): heads is one-to-one, so it is
-- merged into department as a nullable foreign key head_id (DSC 6.7).
create table department (
    dept_code varchar(6)  constraint pk_department primary key,
    name      varchar(40) not null constraint uq_department_name unique,
    floor     int         not null constraint ck_department_floor check (floor between 0 and 20),
    head_id   varchar(6)  null            -- foreign key added after doctor exists
);
-- doctor(...): works_in is many-to-one and total on doctor, so it is merged
-- into doctor as a not-null foreign key dept_code.
create table doctor (
    doctor_id  varchar(6)  constraint pk_doctor primary key,
    first_name varchar(30) not null,
    last_name  varchar(30) not null,
    phone      varchar(15) null,
    dept_code  varchar(6)  not null
               constraint fk_doctor_department references department (dept_code)
);
alter table department add constraint fk_department_head
    foreign key (head_id) references doctor (doctor_id);
-- a doctor heads at most one department; departments without a head are allowed
create unique index ux_department_head on department (head_id) where head_id is not null;
go
-- multivalued attribute {specialty} -> own schema
create table doctor_specialty (
    doctor_id varchar(6)
              constraint fk_specialty_doctor references doctor (doctor_id) on delete cascade,
    specialty varchar(40),
    constraint pk_doctor_specialty primary key (doctor_id, specialty)
);
-- composite attribute address(street, city) -> flattened into patient
create table patient (
    patient_id    varchar(8)  constraint pk_patient primary key,
    first_name    varchar(30) not null,
    last_name     varchar(30) not null,
    date_of_birth date        not null,
    street        varchar(60) null,
    city          varchar(30) null
);
-- multivalued attribute {phone} -> own schema
create table patient_phone (
    patient_id varchar(8)
               constraint fk_phone_patient references patient (patient_id) on delete cascade,
    phone      varchar(15),
    constraint pk_patient_phone primary key (patient_id, phone)
);
-- ward_of is many-to-one, total on ward -> merged into ward
create table ward (
    ward_no   int         constraint pk_ward primary key,
    name      varchar(30) not null,
    dept_code varchar(6)  not null
              constraint fk_ward_department references department (dept_code)
);
-- weak entity set bed: key = key of the owner + discriminator bed_no; the
-- identifying relationship needs no schema of its own (DSC 6.7)
create table bed (
    ward_no int constraint fk_bed_ward references ward (ward_no) on delete cascade,
    bed_no  int constraint ck_bed_no check (bed_no > 0),
    constraint pk_bed primary key (ward_no, bed_no)
);
-- occupies: one-to-one, partial on both sides, with attribute admitted.
-- Kept as its own schema (merging it into patient would add three null
-- columns for every patient not in a bed); either key is a candidate key.
create table occupies (
    patient_id varchar(8) constraint pk_occupies primary key
               constraint fk_occupies_patient references patient (patient_id),
    ward_no    int  not null,
    bed_no     int  not null,
    admitted   date not null,
    constraint uq_occupies_bed unique (ward_no, bed_no),
    constraint fk_occupies_bed foreign key (ward_no, bed_no) references bed (ward_no, bed_no)
);
create table drug (
    drug_code  varchar(10) constraint pk_drug primary key,
    name       varchar(40) not null,
    unit_price numeric(8,2) not null constraint ck_drug_price check (unit_price >= 0)
);
-- ternary relationship prescribes; only the current prescription of each
-- (doctor, patient, drug) is kept -> primary key on the three foreign keys
create table prescribes (
    doctor_id  varchar(6)  constraint fk_prescribes_doctor  references doctor (doctor_id),
    patient_id varchar(8)  constraint fk_prescribes_patient references patient (patient_id),
    drug_code  varchar(10) constraint fk_prescribes_drug    references drug (drug_code),
    presc_date date        not null,
    dosage     varchar(40) not null,
    constraint pk_prescribes primary key (doctor_id, patient_id, drug_code)
);
go
-- derived attribute age() -> computed in a view, not stored
create view patient_age as
    select patient_id,
           datediff(year, date_of_birth, cast(getdate() as date))
         - case when dateadd(year, datediff(year, date_of_birth, cast(getdate() as date)), date_of_birth)
                     > cast(getdate() as date) then 1 else 0 end as age
    from patient;
go
-- A requirement that keys cannot express, enforced by a trigger as an example:
-- the head of a department must work in that department.
create trigger trg_department_head on department
after insert, update
as
begin
    set nocount on;
    if exists (select * from inserted i join doctor d on d.doctor_id = i.head_id
               where d.dept_code <> i.dept_code)
        throw 50010, 'The head of a department must work in that department.', 1;
end;
go

/* Requirement-by-requirement enforcement (task 4.3)
   R1  department code unique                 enforced: pk_department
   R2  department name unique                 enforced: uq_department_name
   R3  at most one head per department        enforced: single column head_id
   R4  a doctor heads at most one department  enforced: filtered unique index ux_department_head
   R5  the head works in that department      not by keys; enforced by trigger trg_department_head
   R6  doctor phone optional                  enforced: phone null
   R7  doctor has one or more specialties     NOT enforced: a doctor can have no doctor_specialty
                                              row; needs a procedure that inserts the doctor and the
                                              first specialty in one transaction, or a deferred check
   R8  every doctor works in exactly one dept enforced: dept_code not null + foreign key
   R9  every department has a doctor          NOT enforced (circular with R8); procedure or
                                              application, or a periodic check query
   R10 patient address, any number of phones  enforced: street/city columns, patient_phone
   R11 age needed in reports                  derived in view patient_age
   R12 ward belongs to one department         enforced: ward.dept_code not null + foreign key
   R13 beds numbered within a ward            enforced: pk_bed (ward_no, bed_no), ck_bed_no
   R14 "1, 2, 3, ..." without gaps            NOT enforced: only bed_no > 0; gaps need a trigger
   R15 patient in at most one bed             enforced: pk_occupies on patient_id
   R16 bed holds at most one patient          enforced: uq_occupies_bed
   R17 drug code, name, unit price            enforced: pk_drug, not null, ck_drug_price
   R18 one current prescription per (doctor, patient, drug)  enforced: pk_prescribes
*/

-- Sample data
insert into department (dept_code, name, floor, head_id) values
 ('CARD', 'Cardiology', 2, null), ('PED', 'Paediatrics', 3, null);
insert into doctor (doctor_id, first_name, last_name, phone, dept_code) values
 ('D1', 'Mai', 'Tran', null, 'CARD'), ('D2', 'Hung', 'Le', null, 'PED');
insert into doctor_specialty values ('D1', 'Cardiology'), ('D2', 'Paediatrics'), ('D2', 'Allergology');
update department set head_id = 'D1' where dept_code = 'CARD';   -- PED keeps no head (allowed)
insert into patient (patient_id, first_name, last_name, date_of_birth, street, city) values
 ('P1', 'Lan',  'Vo', '1990-05-01', '12 Le Loi', 'Hanoi'),
 ('P2', 'Tuan', 'Do', '2015-11-20', null,        'Hue');
insert into patient_phone values ('P1', '0901000001'), ('P1', '0901000002');
insert into ward values (1, 'Ward A', 'CARD'), (2, 'Ward B', 'PED');
insert into bed values (1, 1), (1, 2), (2, 1);
insert into occupies values ('P2', 2, 1, '2026-10-05');
insert into drug values ('X', 'Drug X', 1.50), ('Y', 'Drug Y', 4.00);
go
select * from patient_age;   -- age computed from date_of_birth (36 and 11 on 2026-12-10)
go
-- Tests of the constraints
-- expected error 2601: D1 already heads Cardiology (ux_department_head).
update department set head_id = 'D1' where dept_code = 'PED';
go
-- expected error 50010: D2 works in Paediatrics, not Cardiology (trigger).
update department set head_id = 'D2' where dept_code = 'CARD';
go
-- expected error 2627: bed (2, 1) already holds P2 (uq_occupies_bed).
insert into occupies values ('P1', 2, 1, '2026-10-06');
go
-- expected error 547: bed numbers start at 1 (ck_bed_no).
insert into bed values (1, 0);
go
-- Not enforced (R7): a doctor without any specialty is accepted.
insert into doctor (doctor_id, first_name, last_name, phone, dept_code) values ('D3', 'Thu', 'Ngo', null, 'CARD');
select d.doctor_id from doctor d
where  not exists (select * from doctor_specialty s where s.doctor_id = d.doctor_id);   -- expected: D3
delete from doctor where doctor_id = 'D3';
go

/* ======================== Level 3 - Investigate: ternary versus binary */

-- Hypothesis: the claim is false. A ternary relationship records which
-- doctor prescribed which drug to which patient; the three binary projections
-- only record pairs, and their join can combine pairs that come from different
-- prescriptions (DSC 6.9). We expect spurious tuples when two doctors share a
-- patient and the drugs are prescribed by more than one doctor.

-- Instance (as the hint suggests): D1 and D2 share P1 and P2; X and Y are each
-- prescribed by both doctors, but never twice to the same patient.
insert into prescribes values
 ('D1', 'P1', 'X', '2026-10-01', '2 x daily'),
 ('D1', 'P2', 'Y', '2026-10-02', '1 x daily'),
 ('D2', 'P1', 'Y', '2026-10-03', '1 x daily'),
 ('D2', 'P2', 'X', '2026-10-04', '1 x daily');
go
-- The three binary relations (expected: 4 rows each).
drop table if exists dp, px, dx;
select distinct doctor_id, patient_id into dp from prescribes;
select distinct patient_id, drug_code into px from prescribes;
select distinct doctor_id,  drug_code into dx from prescribes;
select (select count(*) from dp) as dp_rows, (select count(*) from px) as px_rows,
       (select count(*) from dx) as dx_rows;
-- Join of the three binary relations. Expected: 8 rows for 4 prescriptions.
select count(*) as joined_rows
from   dp join px on px.patient_id = dp.patient_id
          join dx on dx.doctor_id = dp.doctor_id and dx.drug_code = px.drug_code;
-- join except prescribes: the spurious tuples.
-- Expected: (D1, P1, Y), (D1, P2, X), (D2, P1, X), (D2, P2, Y).
select dp.doctor_id, dp.patient_id, px.drug_code
from   dp join px on px.patient_id = dp.patient_id
          join dx on dx.doctor_id = dp.doctor_id and dx.drug_code = px.drug_code
except
select doctor_id, patient_id, drug_code from prescribes
order by 1, 2, 3;
-- prescribes except join: expected empty (the join loses no tuple, it adds some).
select doctor_id, patient_id, drug_code from prescribes
except
select dp.doctor_id, dp.patient_id, px.drug_code
from   dp join px on px.patient_id = dp.patient_id
          join dx on dx.doctor_id = dp.doctor_id and dx.drug_code = px.drug_code;
go

-- DSC's alternative: an artificial entity set prescription with an identifier
-- and three binary many-to-one relationship sets (merged into it as total,
-- not-null foreign keys). Extra constraint: no two prescription entities may
-- relate the same (doctor, patient, drug) -> unique constraint on the three.
drop table if exists prescription;
create table prescription (
    presc_id   int identity(1,1) constraint pk_prescription primary key,
    doctor_id  varchar(6)  not null constraint fk_prescription_doctor  references doctor (doctor_id),
    patient_id varchar(8)  not null constraint fk_prescription_patient references patient (patient_id),
    drug_code  varchar(10) not null constraint fk_prescription_drug    references drug (drug_code),
    presc_date date        not null,
    dosage     varchar(40) not null,
    constraint uq_prescription unique (doctor_id, patient_id, drug_code)
);
insert into prescription (doctor_id, patient_id, drug_code, presc_date, dosage)
select doctor_id, patient_id, drug_code, presc_date, dosage from prescribes;
-- Each prescription row keeps the three participants together: no spurious
-- tuples (expected: 0 rows in both directions).
select doctor_id, patient_id, drug_code from prescription
except select doctor_id, patient_id, drug_code from prescribes;
select doctor_id, patient_id, drug_code from prescribes
except select doctor_id, patient_id, drug_code from prescription;
go
-- expected error 2627: without uq_prescription this duplicate would be accepted.
insert into prescription (doctor_id, patient_id, drug_code, presc_date, dosage)
values ('D1', 'P1', 'X', '2026-11-01', '1 x daily');
go
