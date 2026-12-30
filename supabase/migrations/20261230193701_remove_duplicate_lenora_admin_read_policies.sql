-- The ALL policies already grant SELECT to the same admin roles.
-- These two standalone SELECT policies duplicated that exact predicate.
DROP POLICY IF EXISTS lenora_education_sources_admin_read
  ON public.lenora_education_sources;
DROP POLICY IF EXISTS lenora_university_coverage_admin_read
  ON public.lenora_university_source_coverage;
