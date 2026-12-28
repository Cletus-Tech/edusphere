revoke all on table public.lenora_notifications from public, anon, authenticated;
grant select on table public.lenora_notifications to authenticated;
grant update (read_at) on table public.lenora_notifications to authenticated;
grant all on table public.lenora_notifications to service_role;

revoke all on table public.lenora_device_tokens from public, anon, authenticated;
grant select, insert, update, delete on table public.lenora_device_tokens to authenticated;
grant all on table public.lenora_device_tokens to service_role;