drop policy if exists "Lenora document insert access" on public.lenora_documents;
create policy "Lenora document insert access" on public.lenora_documents for insert to authenticated
with check (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'))
  or (
    collection_name in ('users','posts','comments','reactions','bookmarks','notifications','ai_conversations','ai_history','exam_sessions','exam_attempts','upload_history','reports','engagements')
    and owner_id = auth.uid()
  )
);
drop policy if exists "Lenora document update access" on public.lenora_documents;
create policy "Lenora document update access" on public.lenora_documents for update to authenticated
using (
  collection_name <> 'audit_logs'
  and (
    exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'))
    or (collection_name in ('users','posts','comments','reactions','bookmarks','notifications','ai_conversations','ai_history','exam_sessions','exam_attempts','upload_history','reports','engagements') and owner_id = auth.uid())
  )
)
with check (
  collection_name <> 'audit_logs'
  and (
    exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'))
    or (collection_name in ('users','posts','comments','reactions','bookmarks','notifications','ai_conversations','ai_history','exam_sessions','exam_attempts','upload_history','reports','engagements') and owner_id = auth.uid())
  )
);
drop policy if exists "Lenora document delete access" on public.lenora_documents;
create policy "Lenora document delete access" on public.lenora_documents for delete to authenticated
using (
  collection_name <> 'audit_logs'
  and (
    exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'))
    or (collection_name in ('users','posts','comments','reactions','bookmarks','notifications','ai_conversations','ai_history','exam_sessions','exam_attempts','upload_history','reports','engagements') and owner_id = auth.uid())
  )
);
