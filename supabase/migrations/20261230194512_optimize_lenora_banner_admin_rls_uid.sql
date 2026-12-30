ALTER POLICY "Published Lenora banners are readable"
  ON public.lenora_banners
  USING (
    is_active = true
    OR EXISTS (
      SELECT 1
      FROM public.profiles p
      WHERE p.id = (SELECT auth.uid())
        AND p.role = ANY (ARRAY['admin', 'super_admin'])
    )
  );
