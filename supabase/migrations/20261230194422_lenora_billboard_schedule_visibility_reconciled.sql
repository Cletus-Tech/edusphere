-- Published billboard slides must be visible before their scheduled start
-- so the client can activate them without another database write.
DROP POLICY IF EXISTS "Active Lenora banners are readable" ON public.lenora_banners;
DROP POLICY IF EXISTS "Published Lenora banners are readable" ON public.lenora_banners;

CREATE POLICY "Published Lenora banners are readable"
  ON public.lenora_banners
  FOR SELECT
  TO anon, authenticated
  USING (
    is_active = true
    OR EXISTS (
      SELECT 1
      FROM public.profiles p
      WHERE p.id = auth.uid()
        AND p.role = ANY (ARRAY['admin', 'super_admin'])
    )
  );
