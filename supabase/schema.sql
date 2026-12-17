-- IMCA Placement and Training Portal: database setup
-- Paste this whole file into Supabase -> SQL Editor -> New query -> Run.
-- It is safe to run once on a new project.

-- ---------- Tables ----------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'student' check (role in ('coordinator','trainer','student')),
  full_name text,
  email text,
  roll text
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
$$ select exists (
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

-- ---------- New user and student linking ----------
-- The first account created becomes the coordinator. Everyone after is a student
-- until the coordinator changes their role. A student account is linked to the
-- student record that has the same email address.
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
declare r text; st text;
begin
  select roll into st from public.students where lower(email) = lower(new.email) limit 1;
  select case when exists (select 1 from public.profiles) then 'student' else 'coordinator' end into r;
  insert into public.profiles (id, role, full_name, email, roll)
    values (new.id, r, coalesce(new.raw_user_meta_data->>'full_name', ''), new.email, st);
  if st is not null then
    update public.students set user_id = new.id where roll = st;
  end if;
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.link_student() returns trigger language plpgsql security definer set search_path = public as $$
declare uid uuid;
begin
  if coalesce(new.email, '') <> '' then
    select id into uid from auth.users where lower(email) = lower(new.email) limit 1;
    if uid is not null then
      new.user_id := uid;
      update public.profiles set roll = new.roll where id = uid;
    end if;
  end if;
  return new;
end $$;

create trigger students_link before insert or update of email on public.students
  for each row execute function public.link_student();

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
