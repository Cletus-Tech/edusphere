-- Preserve profile avatars from OAuth metadata while keeping the new
-- education-pathway fields in the auth-user profile trigger.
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
    avatar_url,
    education_stage,
    exam_track
  )
  values (
    new.id,
    new.raw_user_meta_data ->> 'full_name',
    new.email,
    coalesce(
      new.raw_user_meta_data ->> 'avatar_url',
      new.raw_user_meta_data ->> 'picture'
    ),
    nullif(new.raw_user_meta_data ->> 'education_stage', ''),
    nullif(new.raw_user_meta_data ->> 'exam_track', '')
  );
  return new;
end;
$$;
