-- Cache auth.uid() once per statement instead of evaluating it per row.
-- Only raw auth.uid() calls are replaced; already-cached expressions are kept.
DO $migration$
DECLARE
  policy_row record;
  next_using text;
  next_check text;
BEGIN
  FOR policy_row IN
    SELECT tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
      AND (tablename LIKE 'lenora_%' OR tablename = 'profiles')
  LOOP
    next_using := CASE
      WHEN policy_row.qual IS NULL THEN NULL
      ELSE regexp_replace(
        policy_row.qual,
        $pattern$auth\.uid\(\)(?! AS uid)$pattern$,
        $replacement$( SELECT auth.uid() AS uid)$replacement$,
        'g'
      )
    END;
    next_check := CASE
      WHEN policy_row.with_check IS NULL THEN NULL
      ELSE regexp_replace(
        policy_row.with_check,
        $pattern$auth\.uid\(\)(?! AS uid)$pattern$,
        $replacement$( SELECT auth.uid() AS uid)$replacement$,
        'g'
      )
    END;

    IF next_using IS DISTINCT FROM policy_row.qual THEN
      EXECUTE format(
        'ALTER POLICY %I ON public.%I USING (%s)',
        policy_row.policyname, policy_row.tablename, next_using
      );
    END IF;
    IF next_check IS DISTINCT FROM policy_row.with_check THEN
      EXECUTE format(
        'ALTER POLICY %I ON public.%I WITH CHECK (%s)',
        policy_row.policyname, policy_row.tablename, next_check
      );
    END IF;
  END LOOP;
END;
$migration$;
