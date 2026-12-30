-- Store education-pathway choices even when email confirmation means
-- Supabase does not return an authenticated session during sign-up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to pg_catalog, public
as $$
begin
  insert into public.profiles (
    id,
    full_name,
    email,
    education_stage,
    exam_track
  )
  values (
    new.id,
    new.raw_user_meta_data ->> 'full_name',
    new.email,
    nullif(new.raw_user_meta_data ->> 'education_stage', ''),
    nullif(new.raw_user_meta_data ->> 'exam_track', '')
  );
  return new;
end;
$$;
