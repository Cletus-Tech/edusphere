CREATE OR REPLACE FUNCTION public.lenora_protect_profile_privileges()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
BEGIN
  IF auth.uid() = OLD.id AND NOT public.is_super_admin() THEN
    IF NEW.role IS DISTINCT FROM OLD.role
      OR NEW.roles IS DISTINCT FROM OLD.roles
      OR NEW.is_suspended IS DISTINCT FROM OLD.is_suspended
      OR NEW.is_verified IS DISTINCT FROM OLD.is_verified
      OR NEW.is_premium IS DISTINCT FROM OLD.is_premium THEN
      RAISE EXCEPTION 'Only an authorized administrator can change profile privileges';
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

-- This is a trigger-only function. It must not be callable as a public RPC.
REVOKE ALL ON FUNCTION public.lenora_protect_profile_privileges()
  FROM PUBLIC, anon, authenticated, service_role;
