-- The profiles SELECT policy is scoped to public so authenticated owners
-- and administrators can use it. Anonymous callers need to evaluate its
-- SECURITY DEFINER predicate, which returns false when auth.uid() is null.
GRANT EXECUTE ON FUNCTION public.is_admin() TO anon;
