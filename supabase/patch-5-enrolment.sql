-- Adds the enrolment number to students. Safe to run again.
alter table public.students add column if not exists enrolment text;
