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
