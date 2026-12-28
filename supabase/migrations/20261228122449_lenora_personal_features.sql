-- Lenora personal profile support, notes, downloads and certificates.
-- Additive migration only: it does not alter or delete existing Lenora records.

create table if not exists public.lenora_notes (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  body text not null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.lenora_downloads (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  file_type text not null default '',
  storage_path text,
  download_url text,
  created_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.lenora_certificates (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  issuer text,
  verification_code text,
  download_url text,
  issued_at timestamptz not null default timezone('utc', now()),
  created_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.lenora_support_requests (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null check (char_length(subject) between 1 and 120),
  message text not null,
  status text not null default 'open'
    check (status in ('open', 'in_progress', 'resolved', 'closed')),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists lenora_notes_user_updated_idx
  on public.lenora_notes (user_id, updated_at desc);
create index if not exists lenora_downloads_user_created_idx
  on public.lenora_downloads (user_id, created_at desc);
create index if not exists lenora_certificates_user_issued_idx
  on public.lenora_certificates (user_id, issued_at desc);
create index if not exists lenora_support_requests_user_created_idx
  on public.lenora_support_requests (user_id, created_at desc);
create index if not exists lenora_support_requests_status_idx
  on public.lenora_support_requests (status, created_at desc);

create or replace function public.lenora_set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

drop trigger if exists lenora_notes_set_updated_at on public.lenora_notes;
create trigger lenora_notes_set_updated_at
before update on public.lenora_notes
for each row execute function public.lenora_set_updated_at();

drop trigger if exists lenora_support_requests_set_updated_at on public.lenora_support_requests;
create trigger lenora_support_requests_set_updated_at
before update on public.lenora_support_requests
for each row execute function public.lenora_set_updated_at();

create or replace function public.is_lenora_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.profiles p
      where p.id = auth.uid()
        and (
          p.role in ('super_admin', 'admin', 'moderator')
          or coalesce(p.roles, '{}'::text[]) && array[
            'super_admin',
            'admin',
            'moderator',
            'institution_admin'
          ]::text[]
        )
    );
$$;

-- This helper is used only by authenticated RLS policies.
revoke all on function public.is_lenora_admin() from public;
grant execute on function public.is_lenora_admin() to authenticated;

alter table public.lenora_notes enable row level security;
alter table public.lenora_downloads enable row level security;
alter table public.lenora_certificates enable row level security;
alter table public.lenora_support_requests enable row level security;

create policy "Users manage their own notes"
on public.lenora_notes
for all
to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

create policy "Users view and create their own downloads"
on public.lenora_downloads
for all
to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

create policy "Users view their own certificates"
on public.lenora_certificates
for select
to authenticated
using (user_id = auth.uid());

create policy "Authorized administrators manage certificates"
on public.lenora_certificates
for all
to authenticated
using (public.is_lenora_admin())
with check (public.is_lenora_admin());

create policy "Users create and view their own support requests"
on public.lenora_support_requests
for select
to authenticated
using (user_id = auth.uid() or public.is_lenora_admin());

create policy "Users create support requests for themselves"
on public.lenora_support_requests
for insert
to authenticated
with check (user_id = auth.uid());

create policy "Authorized administrators update support requests"
on public.lenora_support_requests
for update
to authenticated
using (public.is_lenora_admin())
with check (public.is_lenora_admin());


-- Explicit Data API privileges; RLS remains the row-level authorization layer.
grant select, insert, update, delete on public.lenora_notes to authenticated;
grant select, insert, update on public.lenora_downloads to authenticated;
grant select, insert, update, delete on public.lenora_certificates to authenticated;
grant select, insert, update on public.lenora_support_requests to authenticated;

-- Personal feature screens use Supabase Postgres Changes streams.
-- Add these tables without replacing the existing publication or its members.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'lenora_notes'
  ) then
    alter publication supabase_realtime add table public.lenora_notes;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'lenora_downloads'
  ) then
    alter publication supabase_realtime add table public.lenora_downloads;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'lenora_certificates'
  ) then
    alter publication supabase_realtime add table public.lenora_certificates;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'lenora_support_requests'
  ) then
    alter publication supabase_realtime add table public.lenora_support_requests;
  end if;
end;
$$;
