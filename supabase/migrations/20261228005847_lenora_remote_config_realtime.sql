do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='lenora_app_settings') then
    alter publication supabase_realtime add table public.lenora_app_settings;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='lenora_feature_flags') then
    alter publication supabase_realtime add table public.lenora_feature_flags;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='lenora_banners') then
    alter publication supabase_realtime add table public.lenora_banners;
  end if;
end $$;
