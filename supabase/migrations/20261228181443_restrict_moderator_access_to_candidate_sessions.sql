-- Keep the legacy Supabase-backed CBT session store observable through
-- Supabase Realtime while ensuring moderators cannot inspect other
-- candidates' sessions or submitted attempts.

ALTER TABLE public.lenora_documents REPLICA IDENTITY FULL;

CREATE POLICY "CBT session visibility is limited to owner and admins"
ON public.lenora_documents
AS RESTRICTIVE
FOR SELECT
TO authenticated
USING (
  collection_name NOT IN ('exam_sessions', 'exam_attempts')
  OR owner_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role IN ('admin', 'super_admin')
  )
);
