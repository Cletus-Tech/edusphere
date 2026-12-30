UPDATE public.lenora_documents AS attempt
SET owner_id = (attempt.data ->> 'userId')::uuid,
    updated_at = now()
WHERE attempt.collection_name = 'exam_attempts'
  AND coalesce(attempt.data ->> 'userId', '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  AND attempt.owner_id IS DISTINCT FROM (attempt.data ->> 'userId')::uuid
  AND EXISTS (
    SELECT 1
    FROM auth.users AS candidate
    WHERE candidate.id = (attempt.data ->> 'userId')::uuid
  );
