"""Build the v2 lecturer solution documents of IDB201 Labs 1, 2, 4 and 5.

Usage:  python materials/labs/build_lab_solutions_v2.py [output_dir]
Default output: IDB201_ket-qua-sua_lan1_2/3_labs/IDB201_LabN_Solution_v2.docx

The layout follows IDB201_Lab3_Solution_v2.docx (python-docx default template,
US Letter, Light Shading Accent 1 tables). Every result quoted here was measured
on SQL Server 2022 (16.0.4335.5) on 2026-12-10 by running
materials/labs/sql/solutions/labN_solution_v2.sql on a fresh database.
Figures: materials/labs/solutions_v2_assets (lab4_er.dot -> dot -Tpng -Gdpi=200;
lab5_selectivity_chart.py -> matplotlib).
"""
import os
import sys

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_TAB_ALIGNMENT
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, Twips

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASSETS = os.path.join(ROOT, "materials", "labs", "solutions_v2_assets")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "IDB201_ket-qua-sua_lan1_2", "3_labs")

RUN_NOTE = ("Executed on 10 December 2026 on SQL Server 2022 (16.0.4335.5, Developer edition, "
            "Docker container) against a freshly created database: the script ran from top to "
            "bottom, and only the statements marked -- expected error failed.")
RUN_NOTE_NO_ERRORS = ("Executed on 10 December 2026 on SQL Server 2022 (16.0.4335.5, Developer edition, "
                      "Docker container) against a freshly created database: the script ran from top to "
                      "bottom without errors and left the data unchanged.")


# --------------------------------------------------------------------------- helpers
class Doc:
    def __init__(self, lab_no, title, subtitle, script, intro_extra=None, run_note=RUN_NOTE):
        self.lab_no = lab_no
        self.d = Document()
        sec = self.d.sections[0]
        sec.page_width, sec.page_height = Twips(12240), Twips(15840)
        sec.top_margin = sec.bottom_margin = Twips(1080)
        sec.left_margin = sec.right_margin = Twips(1152)
        hp = sec.header.paragraphs[0]
        hp.text = f"IDB201  |  Lab {lab_no}  |  Lecturer copy • v2.0"
        fp = sec.footer.paragraphs[0]
        fp.paragraph_format.tab_stops.add_tab_stop(Twips(12240 - 2 * 1152), WD_TAB_ALIGNMENT.RIGHT)
        fp.text = "IDB201 • Introduction to Databases\tLecturer reference"
        self.d.add_paragraph(f"Lab {lab_no}: Sample solution", style="Title")
        self.p(subtitle)
        self.p("Lecturer copy — do not distribute before the submission deadline. "
               f"Revised solution: {script} (the v1 script and document are kept unchanged). "
               + run_note + (" " + intro_extra if intro_extra else ""))

    def h1(self, text):
        self.d.add_heading(text, level=1)

    def h2(self, text):
        self.d.add_heading(text, level=2)

    def p(self, text):
        return self.d.add_paragraph(text)

    def bullets(self, items):
        for it in items:
            self.d.add_paragraph(it, style="List Bullet")

    def code(self, text):
        for line in text.strip("\n").split("\n"):
            par = self.d.add_paragraph(style="No Spacing")
            par.paragraph_format.left_indent = Inches(0.25)
            run = par.add_run(line if line else " ")
            run.font.name = "Courier New"
            run.font.size = Pt(8.5)
        self.d.add_paragraph()

    def table(self, header, rows, widths=None):
        t = self.d.add_table(rows=1, cols=len(header))
        t.style = "Light Shading Accent 1"
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        for i, h in enumerate(header):
            t.rows[0].cells[i].text = h
        for r in rows:
            cells = t.add_row().cells
            for i, v in enumerate(r):
                cells[i].text = str(v)
        if widths:
            t.autofit = False
            for i, w in enumerate(widths):
                t.columns[i].width = Inches(w)
            for row in t.rows:
                for i, w in enumerate(widths):
                    row.cells[i].width = Inches(w)
        self.d.add_paragraph()
        return t

    def image(self, name, width):
        self.d.add_picture(os.path.join(ASSETS, name), width=Inches(width))

    def save(self):
        # the default template's <w:zoom> lacks the required w:percent attribute
        for z in self.d.settings.element.findall(qn("w:zoom")):
            if z.get(qn("w:percent")) is None:
                z.set(qn("w:percent"), "100")
        path = os.path.join(OUT, f"IDB201_Lab{self.lab_no}_Solution_v2.docx")
        self.d.save(path)
        print("wrote", path)


# --------------------------------------------------------------------------- Lab 1
def lab1():
    x = Doc(1, "Lab 1", "SQL queries, NULLs and equivalent formulations | Sessions 13–14",
            "lab1_solution_v2.sql", run_note=RUN_NOTE_NO_ERRORS)
    x.h2("What v2 adds to v1")
    x.bullets([
        "Comments in A4 and A5 that explain null semantics, as the rubric requires.",
        "A3 steps 1–3 (inner versus outer join counts, students without courses), with chronological ordering.",
        "The Investigate hypothesis, the inspection of Biology, and step 5 (data change inside a rolled-back transaction).",
        "Task labels and expected results as comments, so the script can be compared line by line with this document.",
    ])

    x.h1("1. Expected results and explanations")
    x.h2("Level 1 — guided (1.5 points)")
    x.table(["Task", "Measured result"], [
        ["A1", "4 rows: Curie 95,000; Nguyen 92,000; Pham 88,000; Bohr 83,000."],
        ["A2", "6 rows: BI-101 (Mendel), CS-101 sec 1 (Nguyen), CS-101 sec 2 (Le), MA-101 (Pham), "
               "MA-210 (Pham), PH-101 (Curie). teaches is joined on all four section key attributes."],
        ["A3", "Inner join 47 rows; left outer join 49 rows. The two extra rows are S0004 (Dung) and "
               "S0019 (Yen), padded with nulls."],
    ], widths=[0.8, 5.9])
    x.h2("Level 2 — partial hints (4.5 points)")
    x.table(["Task", "Measured result"], [
        ["A4", "salary = null: 0 rows. salary is null: I9000 (Dang)."],
        ["A5", "47 rows, 39 with a grade, 8 with a null grade."],
        ["B1", "Biology 72,000; Mathematics 74,500; Physics 89,000."],
        ["B2", "Biology 3, Comp. Sci. 8, Economics 3, Mathematics 3, Philosophy 0, Physics 3."],
        ["B3", "union: 10 courses; intersect: CS-101; except: BI-101, MA-101, MA-210, PH-101."],
        ["B4", "S0005 (Giang), the only student with MA-101, MA-201 and MA-210."],
    ], widths=[0.8, 5.9])
    x.p("A4. A comparison with null yields unknown, and a where clause keeps only rows for which the "
        "predicate is true, so salary = null returns nothing; is null is a test that is always true or "
        "false (DSC §3.6).")
    x.p("A5. count(*) counts rows; count(grade) counts the non-null values of grade, because every "
        "aggregate except count(*) ignores nulls (DSC §3.7.4). The difference of the two is the number "
        "of null grades.")
    x.p("B1. avg ignores I9000's null salary, so Biology's average is Mendel's 72,000. Comp. Sci. "
        "averages exactly 70,000 and is excluded by the strict comparison.")
    x.p("B2. department must be the preserved side of the outer join, and count(s.ID) must be used: "
        "count(*) would count the null-padded row of Philosophy as 1. An inner join loses Philosophy.")
    x.p("B4. Division is written as ‘there is no Mathematics course that s has not taken’: "
        "not exists (Mathematics courses except the courses of s) (DSC §3.8.3).")

    x.h1("2. Investigate — model mini-report (4 points)")
    x.h2("Hypothesis")
    x.p("Biology has two instructors: Mendel (72,000) and Dang (null). The three formulations are "
        "therefore not equivalent on the University database. F1 (> all) compares every salary with a "
        "null, which is unknown, so it should return no rows. F2 compares with max, which ignores the "
        "null, so it should return the instructors above 72,000. F3 (not exists) should return those "
        "instructors and also Dang, because every comparison with Dang's null salary is unknown, so no "
        "Biology row blocks him. Prediction: 0, 6 and 7 rows.")
    x.h2("Method")
    x.p("Inspect the Biology salaries; run F1, F2 and F3 and record the number of rows and the rows; "
        "then, inside a transaction, give I9000 a salary of 50,000, rerun the three formulations, and "
        "roll back. The final query of the script checks that I9000's salary is null again.")
    x.h2("Evidence")
    x.table(["Formulation", "Rows", "Rows returned"], [
        ["F1  salary > all (Biology salaries)", "0", "—"],
        ["F2  salary > (select max(…))", "6", "Nguyen, Tran, Pham, Curie, Bohr, Keynes"],
        ["F3  not exists (Biology b with b.salary >= i.salary)", "7", "the 6 rows of F2 and Dang (null)"],
        ["Step 5: I9000 salary = 50,000 (rolled back)", "6 / 6 / 6", "F1, F2 and F3 return the same 6 rows"],
    ], widths=[2.8, 0.9, 3.0])
    x.h2("Conclusion")
    x.p("The results confirm the hypothesis. F1 is false or unknown for every instructor because "
        "x > all S is true only if x > s is true for every s in S, and x > null is unknown (DSC §3.6, "
        "§3.8). F2 differs because max skips nulls (DSC §3.7.4): the subquery returns 72,000 and the "
        "null disappears. F3 differs from F2 only in Dang: not exists is true when the subquery is empty, "
        "and for Dang every predicate b.salary >= null is unknown, so the subquery is empty. Once the "
        "null is removed (step 5), all three formulations agree, which shows that the differences come "
        "only from the null.")
    x.p("Best match. F3 does not match the English query: it returns Dang, whose salary is unknown. "
        "F1 is the faithful translation under three-valued logic: it returns only instructors for whom "
        "the condition is certainly true, and with an unknown Biology salary nobody can be shown to earn "
        "more than every Biology instructor. F2 is the right choice only under an explicit assumption "
        "that a null salary means ‘no salary’ and should be ignored; a report that uses F2 should "
        "say so. Reference: DSC §3.6–3.8.")
    x.save()


# --------------------------------------------------------------------------- Lab 2
def lab2():
    x = Doc(2, "Lab 2", "DDL, integrity constraints, views and parameterized queries | Session 19",
            "lab2_solution_v2.sql")
    x.h2("What v2 adds to v1")
    x.bullets([
        "Named constraints and exec sp_help 'membership' (A1 step 6).",
        "Error numbers and a one-line explanation for each violation in A2, marked -- expected error.",
        "Row counts before and after the cascade in A4 (the hint asks for both).",
        "The O'Brien input run through sp_executesql, a comparison with escaping by hand, and the model mini-report.",
    ])

    x.h1("1. Expected results and explanations")
    x.h2("Level 1 — A1 table definitions (2 points)")
    x.table(["Requirement", "Constraint in the solution"], [
        ["identifier generated by the system", "club_id int identity(1,1), primary key pk_club"],
        ["unique name", "name not null, unique uq_club_name"],
        ["optional sponsoring department; club stays when the department is deleted",
         "dept_name null, foreign key fk_club_dept on delete set null"],
        ["founding date, default today", "founded not null default (cast(sysdatetime() as date))"],
        ["maximum size between 5 and 200", "check ck_club_max_size"],
        ["many-to-many membership", "membership with primary key (ID, club_id)"],
        ["membership disappears with the student or the club", "two foreign keys on delete cascade"],
        ["role member / secretary / president, default member", "default 'member', check ck_membership_role"],
        ["join date required", "joined date not null (no default)"],
    ], widths=[3.0, 3.7])
    x.h2("Level 2 — A2 constraint violations (1.5 points)")
    x.table(["Statement", "Error", "Explanation"], [
        ["membership (S0001, 1) again", "2627", "duplicate key of pk_membership"],
        ["membership for S9999", "547", "no student S9999 (fk_membership_student)"],
        ["role 'treasurer'", "547", "value outside ck_membership_role"],
        ["club 'Database Reading Group' again", "2627", "duplicate value of uq_club_name"],
        ["membership without joined", "515", "null into a not-null column without default"],
    ], widths=[2.4, 0.7, 3.6])
    x.h2("A3 views (1.5 points)")
    x.table(["Statement", "Outcome", "Explanation"], [
        ["insert Physics student into cs_students", "error 550",
         "with check option rejects a row that would not be visible through the view"],
        ["insert Comp. Sci. student into cs_students", "1 row inserted",
         "single base table, all columns are base columns, the row satisfies the predicate"],
        ["update dept_size set n = 0", "error 4406",
         "n is an aggregate; no base row corresponds to it, so the view is not updatable (DSC §4.2.4)"],
    ], widths=[2.3, 1.1, 3.3])
    x.p("The inserted student S0100 is deleted afterwards.")
    x.h2("A4 cascading deletes (1 point)")
    x.table(["Rows for CS-347", "section", "teaches", "takes", "prereq"], [
        ["before the delete", "1", "1", "2", "1"],
        ["after the delete (inside the transaction)", "0", "0", "0", "0"],
    ], widths=[2.9, 0.95, 0.95, 0.95, 0.95])
    x.p("course → section and course → prereq.course_id cascade; section → teaches and "
        "section → takes cascade in turn. The transaction is rolled back. Deleting CS-101 fails with "
        "error 547 on the foreign key of prereq.prereq_id: CS-101 is the prerequisite of CS-201 and BI-230, "
        "and that foreign key has no cascading action because SQL Server rejects a second cascade path "
        "from course to prereq (error 1785; see the comment at the top of university_sqlserver.sql).")

    x.h1("2. Investigate — model mini-report (4 points)")
    x.h2("Hypothesis")
    x.p("The application pastes the typed text into the SQL text, so a quote typed by the user ends the "
        "string literal and the rest of the input becomes SQL. An input such as X' or '1'='1 should turn "
        "the condition into a tautology and return every student; an ordinary name with an apostrophe "
        "(O'Brien) should make the statement fail. With sp_executesql the input is the value of a "
        "parameter, so both inputs should return no rows and cause no error.")
    x.h2("Method")
    x.p("Run the concatenated query with the two inputs and print the SQL text; run the parameterized "
        "query with the same inputs; finally run the concatenated query with quotes doubled by "
        "replace(@name, '''', '''''') for comparison.")
    x.h2("Evidence")
    x.table(["Input", "Version", "SQL text executed", "Result"], [
        ["X' or '1'='1", "concatenated", "… where name = 'X' or '1'='1'", "all 20 students"],
        ["X' or '1'='1", "sp_executesql", "… where name = @n", "0 rows"],
        ["O'Brien", "concatenated", "… where name = 'O'Brien'", "errors 102 and 105"],
        ["O'Brien", "sp_executesql", "… where name = @n", "0 rows, no error"],
        ["X' or '1'='1", "quotes doubled", "… where name = 'X'' or ''1''=''1'", "0 rows"],
    ], widths=[1.1, 1.2, 2.9, 1.5])
    x.h2("Conclusion")
    x.p("The hypothesis is confirmed. In the concatenated version the structure of the query depends on "
        "the input: the server parses one string in which data and code are mixed, so the input can add "
        "an or condition or break the syntax. sp_executesql sends the statement with a placeholder and the "
        "value separately; the statement is parsed (and its plan built) before the value is supplied, so "
        "the value can only be compared with name and can never change the query. This is the prepared "
        "statement mechanism of DSC §5.1, which presents SQL injection and its prevention.")
    x.p("Escaping by hand also stopped the attack here, but it is a weaker defense: every programmer must "
        "remember it for every input of every query, the rules differ by context (a number or a column name "
        "is not inside quotes, LIKE patterns need their own escaping) and by DBMS, and a doubled string can "
        "exceed a fixed buffer size and be truncated in the middle of an escape. Parameters remove the whole "
        "class of errors instead of filtering characters.")
    x.save()


# --------------------------------------------------------------------------- Lab 4
def lab4():
    x = Doc(4, "Lab 4", "E-R design, reduction to relational schemas and implementation | Session 31",
            "lab4_solution_v2.sql")
    x.h2("What v2 adds to v1")
    x.bullets([
        "The analysis table (4.0) and the E-R diagram in DSC notation (4.1).",
        "The justification of every combined or omitted schema (4.2).",
        "Named constraints, a requirement-by-requirement enforcement list, a trigger for the head rule, "
        "and tests of the constraints (4.3).",
        "An Investigate instance that follows the hint, both except queries, and DSC's artificial entity set "
        "implemented and tested.",
        "set quoted_identifier on: without it (for example in sqlcmd without -I) the filtered unique index "
        "fails with error 1934 and the rest of the batch is skipped.",
    ])

    x.h1("1. Expected results and explanations")
    x.h2("4.0 Analysis table (1.5 points)")
    x.table(["Element", "Kind", "Key or discriminator", "Notes"], [
        ["department", "entity set", "dept_code", "name unique; floor"],
        ["doctor", "entity set", "doctor_id", "phone optional"],
        ["specialty", "multivalued attribute of doctor", "—", "one or more per doctor"],
        ["patient", "entity set", "patient_id", "date_of_birth"],
        ["address", "composite attribute of patient", "—", "street, city"],
        ["phone (patient)", "multivalued attribute", "—", "any number"],
        ["age", "derived attribute of patient", "—", "from date_of_birth"],
        ["ward", "entity set", "ward_no", "name"],
        ["bed", "weak entity set", "discriminator bed_no", "owner ward; numbers repeat across wards"],
        ["drug", "entity set", "drug_code", "name, unit_price"],
        ["works_in", "relationship doctor–department", "—", "many-to-one; total on doctor"],
        ["heads", "relationship department–doctor", "—", "one-to-one; partial on both sides"],
        ["ward_of", "relationship ward–department", "—", "many-to-one; total on ward"],
        ["bed_ward", "identifying relationship", "—", "many-to-one; total on bed"],
        ["occupies", "relationship patient–bed", "—", "one-to-one; partial on both; attribute admitted"],
        ["prescribes", "ternary relationship", "—", "doctor, patient, drug; attributes presc_date, dosage"],
    ], widths=[1.2, 2.0, 1.4, 2.1])
    x.h2("4.1 E-R diagram (1.5 points)")
    x.image("lab4_er.png", 5.2)
    x.p("Notation (DSC Chapter 6): primary keys underlined; {specialty} and {phone} multivalued; address "
        "composite with indented components; age ( ) derived; bed is a weak entity set (double rectangle) "
        "with identifying relationship bed_ward (double diamond) and discriminator bed_no (marked *; drawn "
        "with a dashed underline in DSC); a double line is total participation; an arrow points to the "
        "‘one’ side; attributes of a relationship set are attached with a dashed line.")
    x.h2("4.2 Reduction to relational schemas (1.5 points)")
    x.table(["Schema", "Keys", "Origin"], [
        ["department(dept_code, name, floor, head_id)", "PK dept_code; FK head_id → doctor",
         "entity set + heads merged (one-to-one)"],
        ["doctor(doctor_id, first_name, last_name, phone, dept_code)", "PK doctor_id; FK dept_code → department",
         "entity set + works_in merged (many-to-one, total)"],
        ["doctor_specialty(doctor_id, specialty)", "PK both; FK doctor_id", "multivalued attribute"],
        ["patient(patient_id, first_name, last_name, date_of_birth, street, city)", "PK patient_id",
         "entity set; composite attribute flattened; age omitted (derived)"],
        ["patient_phone(patient_id, phone)", "PK both; FK patient_id", "multivalued attribute"],
        ["ward(ward_no, name, dept_code)", "PK ward_no; FK dept_code", "entity set + ward_of merged"],
        ["bed(ward_no, bed_no)", "PK (ward_no, bed_no); FK ward_no", "weak entity set; bed_ward not needed"],
        ["occupies(patient_id, ward_no, bed_no, admitted)", "PK patient_id; unique (ward_no, bed_no); FKs",
         "one-to-one relationship kept as a table"],
        ["drug(drug_code, name, unit_price)", "PK drug_code", "entity set"],
        ["prescribes(doctor_id, patient_id, drug_code, presc_date, dosage)", "PK the three FKs",
         "ternary relationship"],
    ], widths=[2.8, 2.0, 1.9])
    x.p("Combined: works_in, ward_of and heads are many-to-one or one-to-one, so their schemas are "
        "merged into the schema of the ‘many’ side (DSC §6.7); total participation gives a not-null "
        "foreign key. heads is partial on both sides, so head_id is nullable. Removed: the identifying "
        "relationship bed_ward, whose schema would be the same as bed; the derived attribute age, computed "
        "in the view patient_age. occupies is partial on both sides; merging it into patient would add "
        "three nullable columns for every patient without a bed, so it is kept as its own table with both "
        "candidate keys declared.")
    x.h2("4.3 Implementation (1.5 points)")
    x.table(["Requirement", "Enforced by"], [
        ["codes, names, keys, drug price, bed numbers > 0", "primary keys, unique, not null, check"],
        ["a doctor heads at most one department", "filtered unique index ux_department_head"],
        ["the head works in that department", "trigger trg_department_head (error 50010)"],
        ["every doctor works in exactly one department; every ward belongs to one", "not-null foreign keys"],
        ["a patient in at most one bed; a bed holds at most one patient", "pk_occupies, uq_occupies_bed"],
        ["one current prescription per (doctor, patient, drug)", "pk_prescribes"],
        ["every doctor has one or more specialties", "not enforced: procedure that inserts the doctor and "
         "the first specialty in one transaction"],
        ["every department has at least one doctor", "not enforced: circular with works_in; procedure, "
         "application or a periodic check"],
        ["beds numbered 1, 2, 3, … without gaps", "not enforced: only bed_no > 0; a trigger could check"],
    ], widths=[3.4, 3.3])
    x.p("Tests in the script: D1 heading a second department → error 2601; D2 (Paediatrics) as head of "
        "Cardiology → error 50010; a second patient in bed (2, 1) → error 2627; bed number 0 → error "
        "547; a doctor without a specialty is accepted, which shows the gap. patient_age gave 36 and 11 "
        "years on 10 December 2026.")

    x.h1("2. Investigate — model mini-report (4 points)")
    x.h2("Hypothesis")
    x.p("The claim is false. A ternary relationship records which doctor prescribed which drug to which "
        "patient; the three binary relationship sets only record pairs. When two doctors share patients "
        "and drugs, the join of the pairs can combine pairs that come from different prescriptions, so it "
        "should produce tuples that were never prescribed (DSC §6.9).")
    x.h2("Method")
    x.p("Following the hint, the instance has two doctors who share both patients, and each drug is "
        "prescribed by both doctors: (D1, P1, X), (D1, P2, Y), (D2, P1, Y), (D2, P2, X). The binary relations "
        "dp, px and dx are derived with select distinct, joined, and compared with prescribes using except "
        "in both directions. DSC's alternative is then implemented as a table prescription and compared in "
        "the same way.")
    x.h2("Evidence")
    x.table(["Query", "Result"], [
        ["dp, px, dx", "4 rows each"],
        ["join of dp, px, dx", "8 rows for 4 prescriptions"],
        ["join except prescribes", "(D1, P1, Y), (D1, P2, X), (D2, P1, X), (D2, P2, Y)"],
        ["prescribes except join", "0 rows"],
        ["prescription versus prescribes, both directions", "0 rows each"],
        ["duplicate (D1, P1, X) into prescription", "error 2627 (uq_prescription)"],
    ], widths=[3.0, 3.7])
    x.h2("Conclusion")
    x.p("The hypothesis is confirmed: the decomposition loses no prescription but adds four spurious ones, "
        "so information is lost — we can no longer tell which of the 8 combinations were really "
        "prescribed. For example (D1, P1, Y) is produced because D1 treats P1, P1 takes Y (from D2) and D1 "
        "prescribes Y (to P2), although D1 never prescribed Y to P1. The original v1 instance of three rows "
        "shows only one spurious tuple; the instance above shows the effect more clearly.")
    x.p("DSC §6.9 replaces a ternary relationship set by an artificial entity set E (here prescription, "
        "with identifier presc_id) and three binary relationship sets E–doctor, E–patient and E–drug, "
        "each many-to-one and total on E. Each E entity keeps its three participants together, so no "
        "spurious combination appears. The price is an extra identifying attribute and an extra constraint: "
        "no two E entities may relate the same (doctor, patient, drug), otherwise E could hold duplicates "
        "that the ternary relationship set cannot. In SQL this is the unique constraint uq_prescription, and "
        "the duplicate insert in the script is rejected by it.")
    x.save()


# --------------------------------------------------------------------------- Lab 5
def lab5():
    x = Doc(5, "Lab 5", "Indexes, execution plans and concurrency | Sessions 48 and 54",
            "lab5_solution_v2.sql",
            "Part 2 was reproduced with two concurrent sqlcmd sessions whose steps were timed with "
            "waitfor delay. The server had 2 CPUs; parallel plans and logical reads may differ slightly "
            "on lab PCs.")
    x.h2("What v2 adds to v1")
    x.bullets([
        "A fix: in v1, Part 1 was a single batch, and the hint with (index(ix_student_big_tot_cred)) failed "
        "to compile (error 308) because the index did not exist when the batch was compiled, so none of "
        "Part 1 ran. v2 puts go after each create index.",
        "sp_spaceused and the index height for 1.1, the number of rows for each k, and the plot for 1.3.",
        "A model Part 1 report for 1.3–1.4 with the four headings required by the Deliverables.",
        "Part 2: a reset before 2.2(b) (after 2.2(a) the balance is 801, not 800), the victim behavior and "
        "the drawn wait-for graph of 2.3.",
        "The model report for 2.4 with the three schedules and their drawn precedence graphs.",
    ])

    x.h1("1. Part 1, Level 1 — scan and seek (1.5 points)")
    x.table(["Query", "Plan", "Logical reads"], [
        ["1.1 name = 'Student 123456', no index", "Clustered Index Scan", "6,085"],
        ["1.2 same, index on name", "Index Seek + Key Lookup (Nested Loops)", "6"],
    ], widths=[2.8, 2.7, 1.2])
    x.p("1.1 (0.75). sp_spaceused reports 48,488 KB of data, i.e. 6,061 pages of 8 KB; the clustered index "
        "has 6,061 leaf pages, 22 pages at level 1 and a root, so its height is 3. The scan reads every leaf "
        "page plus a few index and allocation pages: 6,085 logical reads, the b_r of the linear scan A1 in "
        "DSC §15.3.")
    x.p("1.2 (0.75). With the index, the cost is the height of the name index (3) plus one lookup down the "
        "clustered index (3): 6 reads, the h_i + 1 pattern of an index equality selection (A2/A4 in "
        "DSC §15.3).")

    x.h1("2. Part 1, Level 3 — model report for 1.3–1.4 (2.5 points)")
    x.p("This is the Part 1 report required by the Deliverables (submitted at the end of session 48).")
    x.h2("Hypothesis")
    x.p("1.3: there is a selectivity above which the optimizer no longer uses the index on tot_cred. An "
        "index plan costs about one random lookup per matching row (the height of the clustered index, 3 "
        "pages), whereas the clustered index scan costs a constant number of pages (about 6,085), so the "
        "break-even point should be near 6,085 / 3 ≈ 2,000 rows, about 1% of the table.")
    x.p("1.4: indexed nested-loop join should be by far the most expensive variant for the whole table, "
        "because it performs one index lookup into takes_big for each of the 200,000 students; hash join "
        "and merge join should read each table about once. For a small range of s.ID, a join that reads only "
        "two short sorted ranges should be cheapest.")
    x.h2("Method")
    x.p("With set statistics io on and the actual execution plan enabled, run the selection for k = 0, 2, "
        "5, 10 and 40 and record the number of rows, the plan and the logical reads of student_big; then "
        "force the index for k = 40. Run the join with the optimizer's choice and with option (loop join), "
        "(merge join) and (hash join), and with s.ID between 1 and 50; record the join operator and the "
        "logical reads of both tables. Logical reads stand for the block transfers of the DSC cost model.")
    x.h2("Evidence")
    x.table(["k", "Rows", "Optimizer's plan", "Logical reads"], [
        ["0", "1,242", "Index Seek + Key Lookup", "3,817"],
        ["2", "3,726", "Clustered Index Scan", "6,085"],
        ["5", "7,452", "Clustered Index Scan", "6,085"],
        ["10", "13,664", "Clustered Index Scan", "6,085"],
        ["40", "50,931", "Clustered Index Scan", "6,085"],
        ["40, index forced", "50,931", "Index Seek + Key Lookup", "156,076"],
    ], widths=[1.3, 1.0, 2.7, 1.5])
    x.image("lab5_selectivity.png", 6.2)
    x.table(["Join variant", "Join operator", "student_big", "takes_big"], [
        ["optimizer's choice", "Hash Match (parallel)", "6,390", "7,285"],
        ["option (loop join)", "Nested Loops, seek into takes_big", "6,390", "645,401"],
        ["option (merge join)", "Merge Join, no sort", "6,085", "7,095"],
        ["option (hash join)", "Hash Match (parallel)", "6,390", "7,285"],
        ["s.ID between 1 and 50", "Merge Join of two Clustered Index Seeks", "5", "5"],
    ], widths=[1.6, 2.7, 1.2, 1.2])
    x.h2("Conclusion")
    x.p("1.3. The hypothesis is confirmed. The index plan costs about 3.07 reads per matching row "
        "(3,817 / 1,242 and 156,076 / 50,931 give the same ratio): one random lookup of height 3 per row. "
        "The scan costs a constant 6,085 reads. The two costs are equal at about 6,085 / 3.07 ≈ 2,000 rows, "
        "and the optimizer switches between k = 0 (1,242 rows) and k = 2 (3,726 rows), as predicted. Forcing "
        "the index at k = 40 costs 26 times the scan. This is DSC's observation that a secondary index on a "
        "non-key attribute can be more expensive than a linear scan, because every matching record may need "
        "its own block access, while the scan reads the blocks sequentially (A4 versus A1, DSC §15.3).")
    x.p("1.4. Hash join reads each input once (b_r + b_s; the build input fits in memory, so no partitioning "
        "passes are needed). Indexed nested-loop join costs one index lookup into takes_big per student: "
        "200,000 seeks of about 3 pages, n_r × c in DSC §15.5. Merge join also reads each table once "
        "because both clustered indexes are already sorted on ID, so no sort is needed; it even reads "
        "slightly fewer pages than the parallel hash plan, so the optimizer's preference for hash comes from "
        "its CPU and parallelism estimates, not from I/O alone. With s.ID between 1 and 50 the predicate also "
        "applies to t.ID through the join condition, both inputs become short ranges of the clustered "
        "indexes, already in ID order, and a merge join of two seeks reads only 5 + 5 pages.")

    x.h1("3. Part 2, Levels 1–2 — concurrency")
    x.h2("2.1 Dirty read (1 point)")
    x.table(["Isolation level of B", "What B sees", "Did B wait?"], [
        ["read uncommitted", "400 (A's uncommitted update)", "no"],
        ["read committed", "500, after A's rollback", "yes, until A rolled back"],
    ], widths=[2.0, 2.9, 1.8])
    x.p("At read uncommitted B takes no shared lock and reads A's uncommitted value; at read committed "
        "B's shared lock request waits for A's exclusive lock on the row.")
    x.h2("2.2 Non-repeatable reads and phantoms (1.5 points)")
    x.table(["Case", "A's results", "Did B wait?"], [
        ["(a) read committed, B updates account 3", "800, then 801: non-repeatable read", "no"],
        ["(b) repeatable read, same", "800 twice (after a reset to 800)", "yes, until A committed"],
        ["(c) repeatable read, B inserts a Hanoi account", "4, then 5: phantom", "no"],
        ["(d) serializable, same", "4 twice", "yes, until A committed"],
    ], widths=[2.6, 2.4, 1.7])
    x.p("Without the reset, 2.2(b) starts from 801 because B's update in (a) was committed; A then reads 801 "
        "twice and B's update completes with 802. In the test run without reset A read 801 twice.")
    x.h2("2.3 Deadlock (1 point)")
    x.p("At step 4 one session receives error 1205: ‘Transaction (Process ID …) was deadlocked on lock "
        "resources with another process and has been chosen as the deadlock victim. Rerun the transaction.’ "
        "In the test run the victim was A (SQL Server chooses the cheaper transaction to roll back; either "
        "can be chosen). The victim's transaction is rolled back and its lock released, so the other "
        "update completes; that session is then rolled back too, to keep the balances.")
    x.p("Wait-for graph at the moment of the deadlock (step 4): an edge A → B because A waits for B's "
        "exclusive lock on account 2, and an edge B → A because B waits for A's exclusive lock on account 1. "
        "The cycle is the deadlock (DSC §18.2).")
    x.image("lab5_waitfor.png", 4.6)

    x.h1("4. Part 2, Level 3 — model report for 2.4 (2.5 points)")
    x.h2("Hypothesis")
    x.p("Each isolation level prevents exactly the anomalies listed for it in DSC §17.8: read "
        "uncommitted allows dirty reads; read committed prevents them but allows non-repeatable reads; "
        "repeatable read prevents those but allows phantoms; serializable prevents all three.")
    x.h2("Method")
    x.p("The schedules of 2.1, 2.2(a) and 2.2(c) were run with two sessions; each observed schedule is "
        "written with r (read), w (write), i (insert), c (commit) and a (abort); x1 and x3 are the rows of "
        "accounts 1 and 3, x11 the inserted row and P the predicate branch = 'Hanoi'.")
    x.h2("Evidence")
    x.table(["Task", "Observed schedule", "Precedence graph", "Conflict serializable?"], [
        ["2.1, read uncommitted", "w_A(x1) r_B(x1) c_B a_A", "A → B", "graph acyclic, but B read a value "
         "of an aborted transaction: dirty read; not recoverable, since B committed before A aborted"],
        ["2.2(a), read committed", "r_A(x3) w_B(x3) c_B r_A(x3) c_A", "A → B, B → A", "no (cycle)"],
        ["2.2(c), repeatable read", "r_A(P) i_B(x11) c_B r_A(P) c_A", "A → B, B → A (predicate)",
         "no (cycle); tuple-level analysis sees only B → A"],
    ], widths=[1.3, 1.9, 1.3, 2.2])
    x.image("lab5_precedence.png", 4.2)
    x.p("Precedence graphs of the three observed schedules. An edge Ti → Tj is drawn for each pair of "
        "conflicting operations in which Ti's operation comes first (DSC §17.6); the dashed edge of 2.2(c) "
        "is the conflict between A's predicate read and B's insert.")
    x.p("Observed results: 400 at read uncommitted and 500 at read committed (2.1); 800/801 at read "
        "committed and 800/800 at repeatable read (2.2a–b); 4/5 at repeatable read and 4/4 at "
        "serializable (2.2c–d).")
    x.h2("Conclusion")
    x.p("The observations agree with the table of DSC §17.8, so the hypothesis holds for SQL Server with "
        "locking (read committed snapshot off). For 2.2(a), r_A(x3) before w_B(x3) gives A → B and "
        "w_B(x3) before the second r_A(x3) gives B → A; the cycle means that no serial order explains "
        "A's two different values (DSC §17.6). For 2.2(c), a tuple-level analysis finds no conflict on "
        "the first read, because x11 did not exist yet; the conflict is between A's predicate read and B's "
        "insert of a tuple that satisfies the predicate. That is the phantom phenomenon, which DSC §18.4 "
        "handles with predicate locking or index locking.")
    x.p("Lock behavior (DSC §17.9, §18.1, §18.4): at read uncommitted SQL Server takes no shared "
        "locks for reads, so B read A's dirty value. At read committed shared locks are taken but released "
        "after each statement, so B waits for A's exclusive lock (2.1) but can update between A's two reads "
        "(2.2a). At repeatable read shared locks are held until commit, as in strict two-phase locking, so "
        "B's update waits (2.2b); only existing rows are locked, so a new row can be inserted (2.2c). At "
        "serializable SQL Server also takes key-range locks on the scanned range, a form of index locking, "
        "so B's insert waits (2.2d). The deadlock of 2.3 is the price of two-phase locking: SQL Server "
        "detects the cycle in the wait-for graph and rolls back a victim (DSC §18.2).")
    x.save()


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    lab1()
    lab2()
    lab4()
    lab5()
