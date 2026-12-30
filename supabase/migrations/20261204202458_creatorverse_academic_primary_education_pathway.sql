create table if not exists public.academic_primary_levels (
  id uuid primary key default gen_random_uuid(),
  country_code text not null default 'NG' check (char_length(country_code) = 2),
  curriculum_code text not null,
  label text not null,
  slug text not null,
  age_min smallint,
  age_max smallint,
  description text,
  sort_order integer not null default 0,
  published boolean not null default false,
  created_at timestamptz not null default now(),
  unique(country_code, curriculum_code, slug),
  check (age_min is null or age_min between 3 and 18),
  check (age_max is null or age_max between 3 and 18),
  check (age_min is null or age_max is null or age_min <= age_max)
);

create table if not exists public.academic_primary_subjects (
  id uuid primary key default gen_random_uuid(),
  level_id uuid not null references public.academic_primary_levels(id) on delete cascade,
  name text not null,
  slug text not null,
  description text,
  sort_order integer not null default 0,
  published boolean not null default false,
  created_at timestamptz not null default now(),
  unique(level_id, slug)
);

create table if not exists public.academic_primary_topics (
  id uuid primary key default gen_random_uuid(),
  subject_id uuid not null references public.academic_primary_subjects(id) on delete cascade,
  parent_topic_id uuid references public.academic_primary_topics(id) on delete cascade,
  title text not null,
  slug text not null,
  learning_objectives text,
  sort_order integer not null default 0,
  published boolean not null default false,
  created_at timestamptz not null default now(),
  unique(subject_id, slug)
);

create table if not exists public.academic_primary_resources (
  id uuid primary key default gen_random_uuid(),
  topic_id uuid not null references public.academic_primary_topics(id) on delete cascade,
  title text not null,
  description text,
  resource_type text not null check (resource_type in ('lesson','worksheet','video','link','other')),
  external_url text,
  storage_path text,
  published boolean not null default false,
  sort_order integer not null default 0,
  uploaded_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  check (external_url is not null or storage_path is not null)
);

create index if not exists academic_primary_levels_published_idx
  on public.academic_primary_levels(country_code, published, sort_order);
create index if not exists academic_primary_subjects_level_idx
  on public.academic_primary_subjects(level_id, published, sort_order);
create index if not exists academic_primary_topics_subject_idx
  on public.academic_primary_topics(subject_id, published, sort_order);
create index if not exists academic_primary_resources_topic_idx
  on public.academic_primary_resources(topic_id, published, sort_order);

alter table public.academic_primary_levels enable row level security;
alter table public.academic_primary_subjects enable row level security;
alter table public.academic_primary_topics enable row level security;
alter table public.academic_primary_resources enable row level security;

grant select on public.academic_primary_levels, public.academic_primary_subjects,
  public.academic_primary_topics, public.academic_primary_resources to anon, authenticated;
grant select, insert, update, delete on public.academic_primary_levels,
  public.academic_primary_subjects, public.academic_primary_topics,
  public.academic_primary_resources to authenticated;

create policy academic_primary_levels_public_read
  on public.academic_primary_levels for select to anon, authenticated
  using (published);
create policy academic_primary_levels_admin_manage
  on public.academic_primary_levels for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')))
  with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')));

create policy academic_primary_subjects_public_read
  on public.academic_primary_subjects for select to anon, authenticated
  using (published and exists (
    select 1 from public.academic_primary_levels l where l.id = level_id and l.published
  ));
create policy academic_primary_subjects_admin_manage
  on public.academic_primary_subjects for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')))
  with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')));

create policy academic_primary_topics_public_read
  on public.academic_primary_topics for select to anon, authenticated
  using (published and exists (
    select 1 from public.academic_primary_subjects s
    join public.academic_primary_levels l on l.id = s.level_id
    where s.id = subject_id and s.published and l.published
  ));
create policy academic_primary_topics_admin_manage
  on public.academic_primary_topics for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')))
  with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')));

create policy academic_primary_resources_public_read
  on public.academic_primary_resources for select to anon, authenticated
  using (published and exists (
    select 1 from public.academic_primary_topics t
    join public.academic_primary_subjects s on s.id = t.subject_id
    join public.academic_primary_levels l on l.id = s.level_id
    where t.id = topic_id and t.published and s.published and l.published
  ));
create policy academic_primary_resources_admin_manage
  on public.academic_primary_resources for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')))
  with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')));

comment on table public.academic_primary_levels is 'Published curriculum levels for the CreatorVerse Academic Primary Education pathway.';
comment on table public.academic_primary_subjects is 'Primary curriculum subjects, visible only when their parent level is published.';
comment on table public.academic_primary_topics is 'Primary subject topics and learning objectives.';
comment on table public.academic_primary_resources is 'Reviewed primary learning resources; no child personal data is stored here.';
