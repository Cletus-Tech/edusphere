-- Lenora education-pathway partitioning and premium download entitlements.
-- Additive only: preserves all existing profile and content records.

alter table public.profiles
  add column if not exists education_stage text,
  add column if not exists exam_track text,
  add column if not exists is_premium boolean not null default false;

alter table public.profiles
  drop constraint if exists profiles_education_stage_check;
alter table public.profiles
  add constraint profiles_education_stage_check
  check (education_stage is null or education_stage in ('prevarsity', 'university'));

alter table public.profiles
  drop constraint if exists profiles_exam_track_check;
alter table public.profiles
  add constraint profiles_exam_track_check
  check (
    exam_track is null or exam_track in
    ('WAEC', 'NECO', 'JAMB', 'NABTEB', 'IJMB', 'JUPEB', 'POST_UTME')
  );

-- A learner can edit their own academic pathway, but cannot grant themselves
-- premium access. Premium entitlement changes are restricted to super admins.
create or replace function public.lenora_guard_premium_entitlement()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
begin
  if new.is_premium is distinct from old.is_premium
     and not exists (
       select 1 from public.profiles p
       where p.id = auth.uid() and p.role = 'super_admin'
     ) then
    raise exception 'Only a super administrator can change premium membership.';
  end if;
  return new;
end;
$$;

drop trigger if exists lenora_guard_premium_entitlement on public.profiles;
create trigger lenora_guard_premium_entitlement
before update on public.profiles
for each row execute function public.lenora_guard_premium_entitlement();

-- A private-schema helper checks the parent post's audience without
-- recursively invoking the lenora_documents RLS policy for comments.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated;

create or replace function private.lenora_post_visible_to_current_user(p_post_id text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $
  select auth.uid() is not null and exists (
    select 1
    from public.lenora_documents post
    join public.profiles learner on learner.id = auth.uid()
    where post.collection_name = 'posts'
      and post.document_id = p_post_id
      and coalesce(post.data ->> 'isFlagged', 'false') = 'false'
      and (
        coalesce(post.data ->> 'audienceSegment', 'all') = 'all'
        or coalesce(post.data ->> 'audienceSegment', 'all') = learner.education_stage
      )
  );
$;
revoke all on function private.lenora_post_visible_to_current_user(text) from public;
grant execute on function private.lenora_post_visible_to_current_user(text) to anon, authenticated;

-- Replace the broad published-content read clause with pathway-aware rules.
-- Admins retain moderation access; general content remains visible to all.
drop policy if exists "Lenora document read access" on public.lenora_documents;

create policy "Lenora document read access"
on public.lenora_documents
for select
to anon, authenticated
using (
  ((auth.uid() is not null) and owner_id = auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.role in ('admin', 'super_admin', 'moderator')
  )
  or collection_name = any(array[
    'courses', 'institutions', 'faculties', 'departments', 'levels',
    'semesters', 'subjects', 'contacts', 'banners', 'feature_flags',
    'combination_rules'
  ]::text[])
  or (
    collection_name = 'posts'
    and coalesce(data ->> 'isFlagged', 'false') = 'false'
    and (
      coalesce(data ->> 'audienceSegment', 'all') = 'all'
      or coalesce(data ->> 'audienceSegment', 'all') = (
        select p.education_stage from public.profiles p where p.id = auth.uid()
      )
    )
  )
  or (
    collection_name = 'comments'
    and coalesce(data ->> 'isFlagged', 'false') = 'false'
    and private.lenora_post_visible_to_current_user(data ->> 'postId')
  )
  or (
    collection_name <> 'learning_materials'
    and coalesce(data ->> 'status', '') = 'published'
  )
  or (
    collection_name = 'learning_materials'
    and coalesce(data ->> 'status', '') = 'published'
    and (
      coalesce(data ->> 'audienceSegment', 'all') = 'all'
      or coalesce(data ->> 'audienceSegment', 'all') = (
        select p.education_stage from public.profiles p where p.id = auth.uid()
      )
    )
    and (
      nullif(data ->> 'examTrack', '') is null
      or nullif(data ->> 'examTrack', '') = (
        select p.exam_track from public.profiles p where p.id = auth.uid()
      )
    )
  )
  or coalesce(data ->> 'isActive', 'false') = 'true'
);

-- Explicit privileges remain subject to the RLS policies above.
grant select, update on public.profiles to authenticated;
grant select on public.lenora_documents to anon, authenticated;
