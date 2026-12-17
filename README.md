# IMCA Placement and Training Portal

A single-page portal for the IMCA placement coordinator. Phase 1 covers students, training modules (aptitude and any future module), attendance, test scores, a dashboard and Excel export.

## Features

- Student list: add one by one or import from Excel or CSV (columns: Roll, Name, Batch, Email, Phone, CGPA, Backlogs, Status)
- Training modules: aptitude now, and any new module later, each with trainer, batch and status
- Sessions with attendance, and tests with scores per student
- Dashboard: placement status counts, students below an attendance threshold, module summary
- Export to Excel, and backup or restore as a JSON file

## How data is stored

Data stays in the browser (localStorage) on the computer you use. There is no server and no student login. Download a backup from "Backup and export" regularly.

## Run it

Open `index.html` in a browser, or use the GitHub Pages link once Pages is switched on (Settings, Pages, Deploy from branch, `main`, folder `/root`).

## Roadmap

See the SRS: Phase 2 adds placement drives and eligibility rules, Phase 3 adds reports, Phase 4 adds new modules and a login-based version with a database.
