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
