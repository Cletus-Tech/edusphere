WITH question_counts AS (
  SELECT
    exam.document_id,
    count(question.document_id)::integer AS actual_count
  FROM public.lenora_documents AS exam
  LEFT JOIN public.lenora_documents AS question
    ON question.collection_name = 'questions'
   AND question.data ->> 'examId' = exam.document_id
  WHERE exam.collection_name = 'exams'
  GROUP BY exam.document_id
)
UPDATE public.lenora_documents AS exam
SET data = jsonb_set(
      jsonb_set(
        coalesce(exam.data, '{}'::jsonb),
        '{totalQuestions}',
        to_jsonb(question_counts.actual_count),
        true
      ),
      '{isActive}',
      to_jsonb(
        CASE
          WHEN question_counts.actual_count = 0 THEN false
          ELSE coalesce(exam.data ->> 'isActive', 'true') = 'true'
        END
      ),
      true
    ),
    updated_at = now()
FROM question_counts
WHERE exam.collection_name = 'exams'
  AND exam.document_id = question_counts.document_id;
