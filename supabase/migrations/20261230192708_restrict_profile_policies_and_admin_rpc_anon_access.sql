-- Profile records are private to signed-in users; anonymous reads are
-- intentionally denied by having no applicable profile RLS policy.
ALTER POLICY "profiles admin read" ON public.profiles TO authenticated;
ALTER POLICY "profiles super admin update" ON public.profiles TO authenticated;
ALTER POLICY "read own profile" ON public.profiles TO authenticated;
ALTER POLICY "update own profile" ON public.profiles TO authenticated;

-- These helpers are used by authenticated policies or trusted server code.
-- Anonymous callers do not need direct RPC access to them.
REVOKE EXECUTE ON FUNCTION public.is_admin() FROM anon;
REVOKE EXECUTE ON FUNCTION public.is_lenora_admin() FROM anon;
REVOKE EXECUTE ON FUNCTION public.cv_get_notification_settings() FROM anon;
REVOKE EXECUTE ON FUNCTION public.notify_billboard_audience(uuid) FROM anon;
