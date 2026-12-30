-- Keep the admin university coverage stream available to Supabase Realtime.
-- The existing table RLS policies continue to restrict rows to administrators.
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'lenora_university_source_coverage'
  ) then
    alter publication supabase_realtime
      add table public.lenora_university_source_coverage;
  end if;
end
$$;
