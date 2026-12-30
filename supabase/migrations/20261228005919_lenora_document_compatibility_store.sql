create table if not exists public.lenora_documents (
  collection_name text not null,
  document_id text not null,
  owner_id uuid references auth.users(id) on delete set null default auth.uid(),
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (collection_name, document_id)
);
create index if not exists lenora_documents_collection_updated_idx on public.lenora_documents (collection_name, updated_at desc);
create index if not exists lenora_documents_owner_collection_idx on public.lenora_documents (owner_id, collection_name);
create index if not exists lenora_documents_data_gin_idx on public.lenora_documents using gin (data);
alter table public.lenora_documents enable row level security;
drop policy if exists "Lenora document read access" on public.lenora_documents;
create policy "Lenora document read access" on public.lenora_documents for select to anon, authenticated
using (
  (auth.uid() is not null and owner_id = auth.uid())
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin','moderator'))
  or (
    collection_name in ('courses','institutions','faculties','departments','levels','semesters','subjects','contacts','banners','feature_flags','creator_profile','creator_skills','creator_achievements','creator_documents','creator_projects')
    and (auth.uid() is not null or collection_name in ('courses','institutions','faculties','departments','levels','semesters','subjects','contacts','banners','feature_flags'))
  )
  or coalesce(data->>'isPublished','false') = 'true'
  or coalesce(data->>'isActive','false') = 'true'
  or coalesce(data->>'status','') = 'published'
);
drop policy if exists "Lenora document insert access" on public.lenora_documents;
create policy "Lenora document insert access" on public.lenora_documents for insert to authenticated
with check (
  owner_id = auth.uid()
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'))
);
drop policy if exists "Lenora document update access" on public.lenora_documents;
create policy "Lenora document update access" on public.lenora_documents for update to authenticated
using (
  collection_name <> 'audit_logs'
  and (owner_id = auth.uid() or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')))
)
with check (
  collection_name <> 'audit_logs'
  and (owner_id = auth.uid() or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')))
);
drop policy if exists "Lenora document delete access" on public.lenora_documents;
create policy "Lenora document delete access" on public.lenora_documents for delete to authenticated
using (
  collection_name <> 'audit_logs'
  and (owner_id = auth.uid() or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')))
);
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='lenora_documents') then
    alter publication supabase_realtime add table public.lenora_documents;
  end if;
end $$;
