revoke execute on function public.admin_broadcast_notification_v2(text,text,text,text,uuid,text,text,timestamptz) from public, anon;
revoke execute on function public.admin_list_recent_announcements_v2() from public, anon;
revoke execute on function public.admin_update_notification_settings(jsonb,boolean,boolean,integer) from public, anon;
grant execute on function public.admin_broadcast_notification_v2(text,text,text,text,uuid,text,text,timestamptz) to authenticated;
grant execute on function public.admin_list_recent_announcements_v2() to authenticated;
grant execute on function public.admin_update_notification_settings(jsonb,boolean,boolean,integer) to authenticated;