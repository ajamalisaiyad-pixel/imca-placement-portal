-- IMCA Placement and Training Portal: database setup
-- Paste this whole file into Supabase -> SQL Editor -> New query -> Run.
-- It is safe to run once on a new project.

-- ---------- Tables ----------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'student' check (role in ('coordinator','trainer','student')),
  full_name text,
  email text,
  roll text,
  claimed_roll text
);

create table public.students (
  roll text primary key,
  name text not null,
  batch text,
  email text,
  phone text,
  cgpa text,
  backlogs text,
  status text not null default 'Not registered',
  user_id uuid references auth.users(id) on delete set null
);

create table public.modules (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  trainer_id uuid references auth.users(id) on delete set null,
  trainer_name text,
  batch text,
  status text not null default 'Ongoing'
);

create table public.sessions (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  session_date date not null,
  topic text
);

create table public.attendance (
  session_id uuid not null references public.sessions(id) on delete cascade,
  roll text not null references public.students(roll) on delete cascade on update cascade,
  present boolean not null default false,
  primary key (session_id, roll)
);

create table public.tests (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  name text not null,
  max_marks numeric not null,
  test_date date
);

create table public.scores (
  test_id uuid not null references public.tests(id) on delete cascade,
  roll text not null references public.students(roll) on delete cascade on update cascade,
  marks numeric not null,
  primary key (test_id, roll)
);

create index on public.sessions (module_id);
create index on public.tests (module_id);
create index on public.attendance (roll);
create index on public.scores (roll);

-- ---------- Helper functions ----------
create function public.my_role() returns text language sql stable security definer set search_path = public as
$$ select role from public.profiles where id = auth.uid() $$;

create function public.my_roll() returns text language sql stable security definer set search_path = public as
$$ select roll from public.profiles where id = auth.uid() $$;

create function public.is_coord() returns boolean language sql stable security definer set search_path = public as
$$ select coalesce((select role = 'coordinator' from public.profiles where id = auth.uid()), false) $$;

create function public.owns_module(mid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.modules where id = mid and trainer_id = auth.uid()) $$;

create function public.sees_module(mid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select coalesce(public.my_role(), '') = 'student'
     and exists (
       select 1 from public.modules m
       where m.id = mid
         and (coalesce(m.batch, '') = ''
              or m.batch = (select batch from public.students where roll = public.my_roll()))
     ) $$;

create function public.owns_session(sid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.sessions s where s.id = sid and public.owns_module(s.module_id)) $$;

create function public.owns_test(tid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.tests t where t.id = tid and public.owns_module(t.module_id)) $$;

-- ---------- Row level security ----------
alter table public.profiles   enable row level security;
alter table public.students   enable row level security;
alter table public.modules    enable row level security;
alter table public.sessions   enable row level security;
alter table public.attendance enable row level security;
alter table public.tests      enable row level security;
alter table public.scores     enable row level security;

-- profiles: see your own; the coordinator sees and edits everyone (to set roles)
create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_coord());
create policy profiles_update on public.profiles for update to authenticated
  using (public.is_coord()) with check (public.is_coord());

-- students: the coordinator manages all; a student reads only their own record
create policy students_coord on public.students for all to authenticated
  using (public.is_coord()) with check (public.is_coord());
create policy students_self on public.students for select to authenticated
  using (roll = public.my_roll());

-- modules
create policy modules_coord on public.modules for all to authenticated
  using (public.is_coord()) with check (public.is_coord());
create policy modules_view on public.modules for select to authenticated
  using (trainer_id = auth.uid() or public.sees_module(id));

-- sessions
create policy sessions_view on public.sessions for select to authenticated
  using (public.is_coord() or public.owns_module(module_id) or public.sees_module(module_id));
create policy sessions_write on public.sessions for all to authenticated
  using (public.is_coord() or public.owns_module(module_id))
  with check (public.is_coord() or public.owns_module(module_id));

-- attendance: students see only their own rows
create policy attendance_view on public.attendance for select to authenticated
  using (public.is_coord() or roll = public.my_roll() or public.owns_session(session_id));
create policy attendance_write on public.attendance for all to authenticated
  using (public.is_coord() or public.owns_session(session_id))
  with check (public.is_coord() or public.owns_session(session_id));

-- tests
create policy tests_view on public.tests for select to authenticated
  using (public.is_coord() or public.owns_module(module_id) or public.sees_module(module_id));
create policy tests_write on public.tests for all to authenticated
  using (public.is_coord() or public.owns_module(module_id))
  with check (public.is_coord() or public.owns_module(module_id));

-- scores: students see only their own marks
create policy scores_view on public.scores for select to authenticated
  using (public.is_coord() or roll = public.my_roll() or public.owns_test(test_id));
create policy scores_write on public.scores for all to authenticated
  using (public.is_coord() or public.owns_test(test_id))
  with check (public.is_coord() or public.owns_test(test_id));

-- Roster for trainers: roll, name and batch only (no phone, email or marks)
create view public.roster as
  select roll, name, batch from public.students
  where public.my_role() in ('coordinator', 'trainer');
revoke all on public.roster from anon;
grant select on public.roster to authenticated;

-- ---------- New users ----------
-- The first account created becomes the coordinator. Everyone after starts as a
-- student with no linked record. The coordinator links each student account to a
-- student record on the Users page (nobody is linked automatically by email,
-- because an email address is not proof of identity).
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
declare r text;
begin
  select case when exists (select 1 from public.profiles) then 'student' else 'coordinator' end into r;
  insert into public.profiles (id, role, full_name, email, roll, claimed_roll)
    values (new.id, r, coalesce(new.raw_user_meta_data->>'full_name', ''), new.email, null, nullif(trim(coalesce(new.raw_user_meta_data->>'roll_no', '')), ''));
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Table permissions for logged-in users ----------
-- Row level security above decides which rows each person may see; these grants
-- let the logged-in role use the tables at all (newer Supabase projects do not
-- grant this automatically).
grant usage on schema public to authenticated;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.students, public.modules, public.sessions,
  public.attendance, public.tests, public.scores to authenticated;

-- Only logged-in users may touch the data; the public (anon) key sees nothing.
revoke all on all tables in schema public from anon;

-- ===== Internship and OJT module =====
-- IMCA portal: Internship and OJT module (step 1)
-- Run once in Supabase -> SQL Editor. Safe to run again.

-- ---------- Students: Regular or OJT batch ----------
alter table public.students add column if not exists batch_type text not null default 'Regular';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'students_batch_type_chk') then
    alter table public.students add constraint students_batch_type_chk check (batch_type in ('Regular','OJT'));
  end if;
end $$;

-- ---------- Tables ----------
create table if not exists public.ojt_windows (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  start_date date not null,
  end_date date not null,
  note text,
  check (end_date >= start_date)
);

create table if not exists public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  status text not null default 'Verified' check (status in ('Verified','Watch','Rejected')),
  note text
);
create unique index if not exists companies_name_uq on public.companies (lower(trim(name)));

create table if not exists public.internships (
  id uuid primary key default gen_random_uuid(),
  roll text not null references public.students(roll) on delete cascade on update cascade,
  window_id uuid references public.ojt_windows(id) on delete set null,
  company text not null,
  role text,
  start_date date,
  stipend text,
  offer_path text,
  offer_name text,
  status text not null default 'Submitted'
    check (status in ('Submitted','Under verification','Approved','Rejected','Resubmit','Cancelled')),
  remarks text,
  decided_by text,
  decided_at timestamptz,
  created_at timestamptz not null default now()
);
-- one live application per student
create unique index if not exists internships_one_open on public.internships (roll)
  where status in ('Submitted','Under verification','Approved');

create table if not exists public.batch_history (
  id uuid primary key default gen_random_uuid(),
  roll text not null references public.students(roll) on delete cascade on update cascade,
  from_type text,
  to_type text,
  internship_id uuid references public.internships(id) on delete set null,
  changed_by text,
  changed_at timestamptz not null default now()
);

-- ---------- Helpers ----------
create or replace function public.my_batch_type() returns text language sql stable security definer set search_path = public as $$
  select batch_type from public.students where roll = public.my_roll()
$$;
create or replace function public.window_open(w uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.ojt_windows
    where id = w and (now() at time zone 'Asia/Kolkata')::date between start_date and end_date)
$$;

-- ---------- Rules (triggers) ----------
-- A student's new application always starts as Submitted, with no decision filled in.
create or replace function public.internships_before_insert() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not public.is_coord() then
    new.status := 'Submitted'; new.remarks := null; new.decided_by := null; new.decided_at := null;
  end if;
  return new;
end $$;
drop trigger if exists internships_bi on public.internships;
create trigger internships_bi before insert on public.internships for each row execute function public.internships_before_insert();

-- When the cell approves, the student moves to the OJT batch and the move is logged.
-- Moving back from OJT to Regular is never allowed.
create or replace function public.internships_after_update() returns trigger language plpgsql security definer set search_path = public as $$
declare who text; old_type text;
begin
  if new.status is distinct from old.status then
    select coalesce(nullif(full_name,''), email) into who from public.profiles where id = auth.uid();
    update public.internships set decided_by = who, decided_at = now() where id = new.id and status not in ('Submitted');
    if new.status = 'Approved' then
      select batch_type into old_type from public.students where roll = new.roll;
      if old_type is distinct from 'OJT' then
        update public.students set batch_type = 'OJT' where roll = new.roll;
        insert into public.batch_history (roll, from_type, to_type, internship_id, changed_by) values (new.roll, old_type, 'OJT', new.id, who);
      end if;
      insert into public.companies (name, status) values (trim(new.company), 'Verified')
        on conflict (lower(trim(name))) do update set status = 'Verified';
    end if;
  end if;
  return null;
end $$;
drop trigger if exists internships_au on public.internships;
create trigger internships_au after update on public.internships for each row execute function public.internships_after_update();

create or replace function public.students_no_back_to_regular() returns trigger language plpgsql as $$
begin
  if old.batch_type = 'OJT' and new.batch_type = 'Regular' then
    raise exception 'A student in the OJT batch cannot be moved back to the Regular batch (policy).';
  end if;
  return new;
end $$;
drop trigger if exists students_oneway on public.students;
create trigger students_oneway before update on public.students for each row execute function public.students_no_back_to_regular();

-- ---------- Row level security ----------
alter table public.ojt_windows  enable row level security;
alter table public.companies    enable row level security;
alter table public.internships  enable row level security;
alter table public.batch_history enable row level security;

drop policy if exists windows_view on public.ojt_windows;
create policy windows_view on public.ojt_windows for select to authenticated using (true);
drop policy if exists windows_coord on public.ojt_windows;
create policy windows_coord on public.ojt_windows for all to authenticated using (public.is_coord()) with check (public.is_coord());

drop policy if exists companies_coord on public.companies;
create policy companies_coord on public.companies for all to authenticated using (public.is_coord()) with check (public.is_coord());

drop policy if exists internships_coord on public.internships;
create policy internships_coord on public.internships for all to authenticated using (public.is_coord()) with check (public.is_coord());
drop policy if exists internships_self_view on public.internships;
create policy internships_self_view on public.internships for select to authenticated using (roll = public.my_roll());
-- A student may apply only for themselves, only while a window is open, and only from the Regular batch.
drop policy if exists internships_self_add on public.internships;
create policy internships_self_add on public.internships for insert to authenticated
  with check (roll = public.my_roll() and public.my_batch_type() = 'Regular'
              and window_id is not null and public.window_open(window_id)
              and (offer_path is null or offer_path like auth.uid()::text || '/%'));
-- A student may withdraw an application that nobody has started on yet.
drop policy if exists internships_self_del on public.internships;
create policy internships_self_del on public.internships for delete to authenticated
  using (roll = public.my_roll() and status = 'Submitted');

drop policy if exists history_coord on public.batch_history;
create policy history_coord on public.batch_history for select to authenticated using (public.is_coord());
drop policy if exists history_self on public.batch_history;
create policy history_self on public.batch_history for select to authenticated using (roll = public.my_roll());

grant select, insert, update, delete on public.ojt_windows, public.companies, public.internships to authenticated;
grant select on public.batch_history to authenticated;
revoke all on public.ojt_windows, public.companies, public.internships, public.batch_history from anon;

-- ---------- Private file storage for offer letters ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('offer-letters', 'offer-letters', false, 5242880, array['application/pdf','image/jpeg','image/png'])
  on conflict (id) do update set public = false, file_size_limit = 5242880,
    allowed_mime_types = array['application/pdf','image/jpeg','image/png'];

drop policy if exists offer_insert on storage.objects;
create policy offer_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'offer-letters' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists offer_select on storage.objects;
create policy offer_select on storage.objects for select to authenticated
  using (bucket_id = 'offer-letters' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_coord()));
drop policy if exists offer_delete on storage.objects;
create policy offer_delete on storage.objects for delete to authenticated
  using (bucket_id = 'offer-letters' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_coord()));

-- ===== Enrolment number =====
-- Adds the enrolment number to students. Safe to run again.
alter table public.students add column if not exists enrolment text;

-- ===== Faculty report fields =====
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

-- ---------- Daily attendance: signature sheet scans ----------
-- IMCA portal: daily attendance (signature sheet scan per session). Safe to run again.
alter table public.sessions add column if not exists sheet_path text;
alter table public.sessions add column if not exists sheet_name text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('signature-sheets', 'signature-sheets', false, 5242880, array['application/pdf','image/jpeg','image/png'])
  on conflict (id) do update set public = false, file_size_limit = 5242880,
    allowed_mime_types = array['application/pdf','image/jpeg','image/png'];

-- Folder name = session id. Only the coordinator, or the trainer who owns that session's module.
create or replace function public.sheet_ok(fname text) returns boolean language sql stable security definer set search_path = public as
$$ select public.is_coord() or (case when fname ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
     then public.owns_session(fname::uuid) else false end) $$;

drop policy if exists sheet_insert on storage.objects;
create policy sheet_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'signature-sheets' and public.sheet_ok((storage.foldername(name))[1]));
drop policy if exists sheet_select on storage.objects;
create policy sheet_select on storage.objects for select to authenticated
  using (bucket_id = 'signature-sheets' and public.sheet_ok((storage.foldername(name))[1]));
drop policy if exists sheet_delete on storage.objects;
create policy sheet_delete on storage.objects for delete to authenticated
  using (bucket_id = 'signature-sheets' and public.sheet_ok((storage.foldername(name))[1]));
