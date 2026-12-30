CREATE OR REPLACE FUNCTION private.lenora_comment_visible_to_current_user(p_comment_id text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1
    FROM public.lenora_documents comment
    WHERE comment.collection_name = 'comments'
      AND comment.document_id = p_comment_id
      AND private.lenora_post_visible_to_current_user(comment.data->>'postId')
  );
$function$;

REVOKE ALL ON FUNCTION private.lenora_comment_visible_to_current_user(text)
  FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO anon, authenticated;
GRANT EXECUTE ON FUNCTION private.lenora_comment_visible_to_current_user(text)
  TO anon, authenticated;

ALTER POLICY "Lenora document read access"
ON public.lenora_documents
USING (
  owner_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role IN ('admin', 'super_admin')
  )
  OR collection_name = ANY (ARRAY[
    'courses', 'institutions', 'faculties', 'departments',
    'levels', 'semesters', 'subjects', 'contacts',
    'banners', 'feature_flags', 'combination_rules'
  ])
  OR (collection_name = 'categories'
      AND COALESCE(data->>'isActive', 'true') = 'true')
  OR (collection_name = 'communities'
      AND COALESCE(data->>'isActive', 'true') = 'true')
  OR (collection_name = 'posts'
      AND COALESCE(data->>'isFlagged', 'false') = 'false'
      AND (
        COALESCE(data->>'audienceSegment', 'all') = 'all'
        OR COALESCE(data->>'audienceSegment', 'all') = (
          SELECT p.education_stage FROM public.profiles p
          WHERE p.id = (SELECT auth.uid())
        )
      ))
  OR (collection_name = 'comments'
      AND private.lenora_post_visible_to_current_user(data->>'postId'))
  OR (collection_name = 'reactions'
      AND (
        (data->>'targetType' = 'post'
          AND private.lenora_post_visible_to_current_user(data->>'targetId'))
        OR
        (data->>'targetType' = 'comment'
          AND private.lenora_comment_visible_to_current_user(data->>'targetId'))
      ))
  OR (collection_name = 'learning_materials'
      AND data->>'status' = 'published'
      AND (
        COALESCE(data->>'audienceSegment', 'all') = 'all'
        OR COALESCE(data->>'audienceSegment', 'all') = (
          SELECT p.education_stage FROM public.profiles p
          WHERE p.id = (SELECT auth.uid())
        )
      )
      AND (
        data->>'examTrack' IS NULL
        OR data->>'examTrack' = (
          SELECT p.exam_track FROM public.profiles p
          WHERE p.id = (SELECT auth.uid())
        )
      ))
  OR (collection_name = 'learning_content'
      AND data->>'status' = 'published')
  OR (collection_name = 'exams'
      AND COALESCE(data->>'isActive', 'false') = 'true'
      AND (
        COALESCE(data->>'audienceSegment', 'all') = 'all'
        OR COALESCE(data->>'audienceSegment', 'all') = (
          SELECT p.education_stage FROM public.profiles p
          WHERE p.id = (SELECT auth.uid())
        )
      )
      AND (
        data->>'examTrack' IS NULL
        OR data->>'examTrack' = (
          SELECT p.exam_track FROM public.profiles p
          WHERE p.id = (SELECT auth.uid())
        )
      ))
  OR (collection_name = 'questions'
      AND private.lenora_exam_visible_to_current_user(data->>'examId'))
  OR collection_name IN ('badges', 'leaderboard')
  OR (collection_name = 'creator_profile'
      AND COALESCE(data->>'isPublished', 'false') = 'true')
  OR (collection_name IN (
        'creator_skills', 'creator_achievements',
        'creator_documents', 'creator_projects'
      )
      AND COALESCE(data->>'isPublished', 'true') = 'true')
  OR (collection_name = 'payment_methods'
      AND COALESCE(data->>'isActive', 'true') = 'true')
);
