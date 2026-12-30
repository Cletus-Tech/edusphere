-- Profile rows remain protected by the existing RLS policies.
-- Granting SELECT to anon is required because public-read policies on
-- banners/settings evaluate admin predicates against profiles. RLS returns
-- zero profile rows to anonymous callers; no profile data becomes public.
REVOKE ALL ON TABLE public.profiles FROM anon;
GRANT SELECT ON TABLE public.profiles TO anon;
