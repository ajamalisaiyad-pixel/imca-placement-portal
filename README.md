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

## Notes

- Never put the Supabase `service_role` key or the database password in this repo.
- Do not store real student data in the repo; it belongs in the database.
