-- Apply the same education-pathway partition to exams and their question rows.
create or replace function private.lenora_exam_visible_to_current_user(p_exam_id text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.lenora_documents exam
    join public.profiles learner on learner.id = auth.uid()
    where auth.uid() is not null
      and exam.collection_name = 'exams'
      and exam.document_id = p_exam_id
      and coalesce(exam.data ->> 'isActive', 'false') = 'true'
      and (
        coalesce(exam.data ->> 'audienceSegment', 'all') = 'all'
        or coalesce(exam.data ->> 'audienceSegment', 'all') = learner.education_stage
      )
      and (
        nullif(exam.data ->> 'examTrack', '') is null
        or nullif(exam.data ->> 'examTrack', '') = learner.exam_track
      )
  );
$$;
revoke all on function private.lenora_exam_visible_to_current_user(text) from public;
grant execute on function private.lenora_exam_visible_to_current_user(text) to anon, authenticated;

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
  or (
    collection_name = 'exams'
    and coalesce(data ->> 'isActive', 'false') = 'true'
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
  or (
    collection_name = 'questions'
    and private.lenora_exam_visible_to_current_user(data ->> 'examId')
  )
  or (
    collection_name not in ('learning_materials', 'exams', 'questions')
    and coalesce(data ->> 'status', '') = 'published'
  )
  or (
    collection_name not in ('learning_materials', 'exams', 'questions')
    and coalesce(data ->> 'isActive', 'false') = 'true'
  )
);
