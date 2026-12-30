create table if not exists public.lenora_app_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
create table if not exists public.lenora_feature_flags (
  feature_key text primary key,
  label text not null,
  is_enabled boolean not null default true,
  enabled_for_institution_ids text[] not null default '{}',
  min_app_version text,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
create table if not exists public.lenora_banners (
  banner_id text primary key,
  image_url text not null default '',
  title text,
  deep_link text,
  display_order integer not null default 0,
  is_active boolean not null default true,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
alter table public.lenora_app_settings enable row level security;
alter table public.lenora_feature_flags enable row level security;
alter table public.lenora_banners enable row level security;
drop policy if exists "Lenora settings are readable" on public.lenora_app_settings;
create policy "Lenora settings are readable" on public.lenora_app_settings for select to anon, authenticated using (true);
drop policy if exists "Lenora admins manage settings" on public.lenora_app_settings;
create policy "Lenora admins manage settings" on public.lenora_app_settings for all to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')))
with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')));
drop policy if exists "Lenora feature flags are readable" on public.lenora_feature_flags;
create policy "Lenora feature flags are readable" on public.lenora_feature_flags for select to anon, authenticated using (true);
drop policy if exists "Lenora admins manage feature flags" on public.lenora_feature_flags;
create policy "Lenora admins manage feature flags" on public.lenora_feature_flags for all to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')))
with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')));
drop policy if exists "Active Lenora banners are readable" on public.lenora_banners;
create policy "Active Lenora banners are readable" on public.lenora_banners for select to anon, authenticated
using (is_active = true and (starts_at is null or starts_at <= now()) and (ends_at is null or ends_at >= now())
or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')));
drop policy if exists "Lenora admins manage banners" on public.lenora_banners;
create policy "Lenora admins manage banners" on public.lenora_banners for all to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')))
with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin')));
