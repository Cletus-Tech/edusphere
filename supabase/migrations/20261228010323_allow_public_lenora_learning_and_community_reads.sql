drop policy if exists "Lenora document read access" on public.lenora_documents;
create policy "Lenora document read access" on public.lenora_documents for select to anon, authenticated
using (
  (auth.uid() is not null and owner_id = auth.uid())
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin','moderator'))
  or collection_name in ('courses','institutions','faculties','departments','levels','semesters','subjects','contacts','banners','feature_flags','combination_rules')
  or (collection_name in ('posts','comments') and coalesce(data->>'isFlagged','false') = 'false')
  or coalesce(data->>'isPublished','false') = 'true'
  or coalesce(data->>'isActive','false') = 'true'
  or coalesce(data->>'status','') = 'published'
);
