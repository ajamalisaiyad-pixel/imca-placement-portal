-- Faculty type on modules, and in/out time + location on sessions (for the faculty session report).
-- Safe to run again.
alter table public.modules  add column if not exists faculty_type text not null default 'Internal';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'modules_faculty_type_chk') then
    alter table public.modules add constraint modules_faculty_type_chk check (faculty_type in ('Internal','External'));
  end if;
end $$;
alter table public.sessions add column if not exists in_time  time;
alter table public.sessions add column if not exists out_time time;
alter table public.sessions add column if not exists location text;
