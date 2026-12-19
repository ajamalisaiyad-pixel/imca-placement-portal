# IMCA Placement and Training Portal

Web portal for the IMCA placement cell: students, training modules (aptitude and any future module), attendance, test scores, dashboards and Excel export, with logins for three roles.

| Role | What they can do |
| --- | --- |
| Coordinator | Everything: students, modules, trainers, attendance, scores, users, export |
| Trainer | Only their own modules: sessions, attendance and scores for the class roster (roll, name, batch) |
| Student | Only their own record: attendance, scores, placement status |

## Files

- `index.html` – the portal (Supabase database and login)
- `config.js` – Supabase URL and publishable key (safe to publish; the database rules protect the data)
- `supabase/schema.sql` – tables, access rules and triggers. Run once in Supabase, SQL Editor
- `local.html` – older browser-only version with no login (data stays in the browser)

## Setup

1. Supabase: create a project, open SQL Editor, paste `supabase/schema.sql`, run.
2. Supabase, Authentication, Sign In / Providers, Email: turn off "Confirm email" if you want accounts to work without email confirmation.
3. Put the project URL and publishable key in `config.js`.
4. Deploy on Vercel (import this repo, preset Other). Each push to `main` redeploys.
5. Create the first account on the site. It becomes the coordinator.
6. Add students (or import Excel).
7. Students open the site, click Create account, and sign in. In the Users tab the coordinator links each new account to the right student record (an email match is suggested, never applied automatically). Students see nothing until linked.
8. In the Users tab, set visiting faculty to Trainer, then assign them to a module.

Existing projects: run `supabase/patch-2-security.sql` once in the SQL Editor (fixes trainer visibility and removes automatic email linking).

## Password resets and student logins (no email needed)

Supabase's built-in email only reaches a few addresses, so the coordinator manages passwords:

- Users page, Reset password: gives the user a temporary password (shown once). They change it on the Account page.
- Students page, Create login: creates a confirmed account from the student's email, links it to their record and shows a temporary password.

These use `api/admin.js` on Vercel and need one environment variable, `SUPABASE_SERVICE_ROLE_KEY` (the Supabase secret key). Set it in Vercel, Settings, Environment Variables, then redeploy. Never put it in the code or share it.

To let people reset by email instead, set up custom SMTP in Supabase, edit the Reset Password email template to show `{{ .Token }}`, then set `emailReset: true` in `config.js`.

If the coordinator forgets their own password: Supabase dashboard, Authentication, Users, open your user, Send password recovery (needs Site URL set under URL Configuration).

## Notes

- Never put the Supabase `service_role` key or the database password in this repo.
- Do not store real student data in the repo; it belongs in the database.

## Student self sign-up
Students open the main link and press **Create your account** (name, roll number, email, password). Their roll number is saved only as a hint (`profiles.claimed_roll`). They see "Waiting for the placement cell" until the coordinator links them on the **Users** page (the claimed roll is suggested there). Run `supabase/patch-3-student-signup.sql` once on an existing database.

## Internship and OJT module (policy: Internship / OJT Batch Transition)
- **Coordinator** (Internships page): creates application windows, reviews applications (Start verification, Approve, Resubmit, Reject, Cancel approval, with a remark), views offer letters, keeps a company list (Verified / Watch / Rejected).
- **Student** (Internship / OJT page): sees windows, applies only while a window is open and only from the Regular batch, uploads the offer letter (PDF/JPG/PNG, 5 MB, private storage), sees status and remarks, can withdraw while still "Submitted".
- **Approval** moves the student to the OJT batch and logs it. Moving back from OJT to Regular is blocked in the database, even for the coordinator.
- Run `supabase/run-this-once.sql` (or `patch-4-internships.sql`) once in the Supabase SQL Editor. It also creates the private `offer-letters` storage bucket.

## Student list upload
Students page, **Upload student list (Excel)**. Columns: Sr No, Divisions, Roll No., Enrolment Number, Name, Contact No., email (title rows above the header are fine; "Download blank format" gives the template). Division is stored as the batch, the enrolment number is saved (run `run-this-once.sql` once), a preview with counts is shown before importing, and existing roll numbers are skipped.

## Faculty reports
Training modules now have a faculty type (Internal / External); sessions have in time, out time and location. **Faculty reports** (coordinator and trainers) builds a printable A4 landscape report with the university logo: summary per faculty, session rows (name, date, room, in/out, duration, students present, blank signature box), totals and signature lines. Filter by internal/external, module and dates; **Print / Save as PDF** or **Download Excel**. Needs `patch-6-faculty-report.sql` (included in `run-this-once.sql`).

## Hard-copy application form
`assets/internship-application-form.pdf` and the editable `assets/internship-application-form.docx` (built by `forms/build-docx.js`; PDF source: `forms/internship-application-form.html`) is the printable Internship / OJT application form: student, company and internship details, documents attached, student declaration, and an IIPC office-use verification block. It is linked on the student Internship page and the coordinator Internships page. To change it, edit the HTML and re-export to PDF from Chrome (A4 portrait).

## Bulk link
Users page, **Ready to link**: accounts whose typed roll number (ignoring case and spaces) matches exactly one unlinked student are listed with ticks. Accounts whose name looks different are left unticked. **Link selected students** links them in one go. Accounts with a duplicate claim, unknown roll, blank roll, or an already-linked student are listed under **Needs your check** and are linked by hand.

## Users and Students: add, edit, delete
- **Users**: **Add user** (name, email, role, optionally link a free student record) creates a confirmed login and shows a temporary password once. **Edit** changes name and email. **Delete** removes the login (never your own); the student record and its data stay and can be linked to a new account. These use `/api/admin` and need `SUPABASE_SERVICE_ROLE_KEY` in Vercel.
- **Students**: **Edit** changes name, division, enrolment number, email, phone, CGPA and backlogs (roll number is fixed). Add and Delete were already there.

## Daily attendance

- **Upload attendance sheet** (Training modules page, coordinator): an Excel sheet with Roll No., Enrollment no., Student Name, Division, and one column per session under a module header such as `Aptitude Training (Kathan Sir)`, with the dates in the row below. `1` = present, blank = absent. It adds missing students, creates the modules and sessions, and writes attendance. It is safe to upload again: it never turns an existing mark into absent, and new date columns are added.
- **Daily marking** (session view): division chips, search, "Shown present / absent", and a box to paste the roll numbers from the signature sheet. Sessions in the future cannot be marked.
- **Signature sheet**: attach a PDF/JPG/PNG scan to each session (private bucket `signature-sheets`, coordinator and the module's own trainer only).
- **Attendance page**: percentage per module and division, students below the minimum (default 75%), and an Excel download in the same layout as the sheet.
- Percentages count only sessions that have been marked. Run `supabase/run-this-once.sql` again to get the new columns and bucket (`patch-7-attendance.sql`).

## Student report card

A printable one-page report card per student (A4 portrait, university logo): student details, internship status, attendance per module with overall result against the minimum (75%), test results, session-wise attendance, remarks and signature lines. Coordinator: Students page, **Report card** on a row, or **Report cards for these N** for the filtered list (for example one division). Student: **View and print my report card** on My records. Use the browser print window and choose Save as PDF to keep a copy.
