-- IMCA portal: run this ONCE in Supabase SQL Editor (security fix + student sign-up)
-- Security patch. Run once in Supabase -> SQL Editor on an existing project.
-- 1) Trainers must not see other trainers' modules; only students use the batch rule.
create or replace function public.sees_module(mid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select coalesce(public.my_role(), '') = 'student'
     and exists (
       select 1 from public.modules m
       where m.id = mid
         and (coalesce(m.batch, '') = ''
              or m.batch = (select batch from public.students where roll = public.my_roll()))
     ) $$;

-- 2) Stop linking accounts to student records by email (anyone could claim a classmate's email).
drop trigger if exists students_link on public.students;
drop function if exists public.link_student();

create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
declare r text;
begin
  select case when exists (select 1 from public.profiles) then 'student' else 'coordinator' end into r;
  insert into public.profiles (id, role, full_name, email, roll)
    values (new.id, r, coalesce(new.raw_user_meta_data->>'full_name', ''), new.email, null);
  return new;
end $$;

-- 3) Undo any email-based links already made by the old trigger (the coordinator relinks on the Users page).
update public.profiles set roll = null where role = 'student';
update public.students set user_id = null;

-- Student self sign-up: remember the roll number a student says they have.
-- Run once in Supabase -> SQL Editor on an existing project.
-- It is only a hint for the coordinator; it never links anything by itself.
alter table public.profiles add column if not exists claimed_roll text;

create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
declare r text;
begin
  select case when exists (select 1 from public.profiles) then 'student' else 'coordinator' end into r;
  insert into public.profiles (id, role, full_name, email, roll, claimed_roll)
    values (new.id, r, coalesce(new.raw_user_meta_data->>'full_name', ''), new.email, null,
            nullif(trim(coalesce(new.raw_user_meta_data->>'roll_no', '')), ''));
  return new;
end $$;
