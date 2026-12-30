-- Global notification settings are read by authenticated clients and trusted
-- server functions; the PUBLIC grant is unnecessary.
REVOKE EXECUTE ON FUNCTION public.cv_get_notification_settings()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cv_get_notification_settings()
  TO authenticated, service_role;
