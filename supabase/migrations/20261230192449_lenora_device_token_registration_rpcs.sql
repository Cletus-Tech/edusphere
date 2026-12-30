CREATE SCHEMA IF NOT EXISTS private;

CREATE OR REPLACE FUNCTION private.lenora_register_device_token(
  p_token text,
  p_platform text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_token text := nullif(btrim(p_token), '');
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in to register this device';
  END IF;
  IF v_token IS NULL OR length(v_token) < 20 OR length(v_token) > 4096 THEN
    RAISE EXCEPTION 'Invalid device token';
  END IF;
  IF p_platform NOT IN ('android', 'ios') THEN
    RAISE EXCEPTION 'Unsupported device platform';
  END IF;

  INSERT INTO public.lenora_device_tokens
    (user_id, token, platform, updated_at, last_seen_at)
  VALUES
    (v_uid, v_token, p_platform, now(), now())
  ON CONFLICT (token) DO UPDATE
    SET user_id = EXCLUDED.user_id,
        platform = EXCLUDED.platform,
        updated_at = EXCLUDED.updated_at,
        last_seen_at = EXCLUDED.last_seen_at;
END;
$function$;

CREATE OR REPLACE FUNCTION private.lenora_unregister_device_token(p_token text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in to unregister this device';
  END IF;
  DELETE FROM public.lenora_device_tokens
  WHERE user_id = v_uid AND token = nullif(btrim(p_token), '');
END;
$function$;

REVOKE ALL ON FUNCTION private.lenora_register_device_token(text, text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.lenora_unregister_device_token(text)
  FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.lenora_register_device_token(text, text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION private.lenora_unregister_device_token(text)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.lenora_register_device_token(p_token text, p_platform text)
RETURNS void
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.lenora_register_device_token(p_token, p_platform);
$function$;

CREATE OR REPLACE FUNCTION public.lenora_unregister_device_token(p_token text)
RETURNS void
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.lenora_unregister_device_token(p_token);
$function$;

REVOKE ALL ON FUNCTION public.lenora_register_device_token(text, text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.lenora_unregister_device_token(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.lenora_register_device_token(text, text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.lenora_unregister_device_token(text)
  TO authenticated;
