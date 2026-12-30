alter table public.profiles
  add column if not exists roles text[] not null default array['student']::text[],
  add column if not exists school text,
  add column if not exists course text,
  add column if not exists institution_id text,
  add column if not exists faculty_id text,
  add column if not exists department_id text,
  add column if not exists level_id text,
  add column if not exists institution_type text,
  add column if not exists semester_id text,
  add column if not exists programme text,
  add column if not exists preferences jsonb not null default '{}'::jsonb,
  add column if not exists notification_settings jsonb not null default '{}'::jsonb,
  add column if not exists is_verified boolean not null default false,
  add column if not exists is_suspended boolean not null default false;
update public.profiles set roles = array[role] where roles = array['student'] and role <> 'student';
create or replace function public.lenora_protect_profile_privileges()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if auth.uid() = old.id and not public.is_super_admin() then
    if new.role is distinct from old.role
      or new.roles is distinct from old.roles
      or new.is_suspended is distinct from old.is_suspended
      or new.is_verified is distinct from old.is_verified then
      raise exception 'Only a super administrator can change profile privileges';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists lenora_protect_profile_privileges on public.profiles;
create trigger lenora_protect_profile_privileges
before update on public.profiles
for each row execute function public.lenora_protect_profile_privileges();
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='profiles') then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;
