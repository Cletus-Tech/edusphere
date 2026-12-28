create table if not exists public.lenora_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  type text not null default 'system',
  title text not null check (char_length(title) between 1 and 180),
  body text not null default '' check (char_length(body) <= 2000),
  href text not null default '/notifications',
  category text not null default 'general',
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  metadata jsonb not null default '{}'::jsonb,
  dedupe_key text unique,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  expires_at timestamptz
);
create index if not exists lenora_notifications_user_created_idx
  on public.lenora_notifications (user_id, created_at desc);
create index if not exists lenora_notifications_user_unread_idx
  on public.lenora_notifications (user_id, created_at desc) where read_at is null;
alter table public.lenora_notifications enable row level security;
revoke all on public.lenora_notifications from anon;
grant select on public.lenora_notifications to authenticated;
grant update (read_at) on public.lenora_notifications to authenticated;
grant all on public.lenora_notifications to service_role;
drop policy if exists "Users read own Lenora notifications" on public.lenora_notifications;
create policy "Users read own Lenora notifications"
  on public.lenora_notifications for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "Users mark own Lenora notifications read" on public.lenora_notifications;
create policy "Users mark own Lenora notifications read"
  on public.lenora_notifications for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create table if not exists public.lenora_device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null unique,
  platform text not null check (platform in ('android','ios')),
  device_label text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);
create index if not exists lenora_device_tokens_user_idx
  on public.lenora_device_tokens (user_id);
alter table public.lenora_device_tokens enable row level security;
revoke all on public.lenora_device_tokens from anon;
grant select, insert, update, delete on public.lenora_device_tokens to authenticated;
grant all on public.lenora_device_tokens to service_role;
drop policy if exists "Users manage own Lenora device tokens" on public.lenora_device_tokens;
create policy "Users manage own Lenora device tokens"
  on public.lenora_device_tokens for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create or replace function private.lenora_push_notification_webhook()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_secret text;
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'CREATORVERSE_PUSH_WEBHOOK_SECRET'
  limit 1;

  if v_secret is null then
    raise exception 'Lenora push webhook secret is not configured in Vault';
  end if;

  perform net.http_post(
    'https://xgdngnekihhnkzurhvpe.supabase.co/functions/v1/lenora-push',
    jsonb_build_object('record', to_jsonb(new), 'type', tg_op, 'table', tg_table_name, 'schema', tg_table_schema),
    '{}'::jsonb,
    jsonb_build_object('Content-Type', 'application/json', 'x-push-webhook-secret', v_secret),
    5000
  );
  return new;
end
$function$;

revoke all on function private.lenora_push_notification_webhook() from public, anon, authenticated;
drop trigger if exists lenora_push_on_notification on public.lenora_notifications;
create trigger lenora_push_on_notification
  after insert on public.lenora_notifications
  for each row execute function private.lenora_push_notification_webhook();

do $publication$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'lenora_notifications'
     ) then
    alter publication supabase_realtime add table public.lenora_notifications;
  end if;
end
$publication$;
