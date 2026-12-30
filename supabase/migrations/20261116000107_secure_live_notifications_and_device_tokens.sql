create policy cv_notifications_select_own
  on public.cv_notifications for select to authenticated
  using (user_id = auth.uid());

create policy cv_notifications_update_own
  on public.cv_notifications for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

grant select, update on public.cv_notifications to authenticated;

create table public.cv_device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null unique,
  platform text not null check (platform in ('android','ios')),
  device_label text,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.cv_device_tokens enable row level security;

create policy cv_device_tokens_select_own on public.cv_device_tokens
  for select to authenticated using (user_id = auth.uid());
create policy cv_device_tokens_insert_own on public.cv_device_tokens
  for insert to authenticated with check (user_id = auth.uid());
create policy cv_device_tokens_update_own on public.cv_device_tokens
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy cv_device_tokens_delete_own on public.cv_device_tokens
  for delete to authenticated using (user_id = auth.uid());

grant select, insert, update, delete on public.cv_device_tokens to authenticated;
create index cv_device_tokens_user_id_idx on public.cv_device_tokens(user_id);
