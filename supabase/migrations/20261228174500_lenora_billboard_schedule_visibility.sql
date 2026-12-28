-- Published billboard slides must be visible to clients before their
-- scheduled start time so the app can activate them without another write.
-- The client still enforces starts_at / ends_at before rendering.
drop policy if exists "Active Lenora banners are readable" on public.lenora_banners;

create policy "Published Lenora banners are readable"
  on public.lenora_banners
  for select
  to anon, authenticated
  using (
    is_active = true
    or exists (
      select 1
      from public.profiles p
      where p.id = auth.uid()
        and p.role = any (array['admin', 'super_admin'])
    )
  );
