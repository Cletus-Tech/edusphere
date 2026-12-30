CREATE OR REPLACE FUNCTION public.lenora_get_education_monitor_secret()
RETURNS text
LANGUAGE sql
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT decrypted_secret
  FROM vault.decrypted_secrets
  WHERE name = 'lenora_education_monitor_secret'
  LIMIT 1;
$function$;

REVOKE ALL ON FUNCTION public.lenora_get_education_monitor_secret()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.lenora_get_education_monitor_secret()
  TO service_role;
