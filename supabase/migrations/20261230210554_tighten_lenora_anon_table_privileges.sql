REVOKE ALL PRIVILEGES ON TABLE
  public.lenora_app_settings,
  public.lenora_banners,
  public.lenora_cbt_malpractice_incidents,
  public.lenora_certificates,
  public.lenora_device_tokens,
  public.lenora_documents,
  public.lenora_downloads,
  public.lenora_education_monitor_runs,
  public.lenora_education_sources,
  public.lenora_feature_flags,
  public.lenora_notes,
  public.lenora_notifications,
  public.lenora_support_requests,
  public.lenora_university_source_coverage,
  public.community_posts,
  public.community_comments
FROM anon;

GRANT SELECT ON TABLE
  public.lenora_app_settings,
  public.lenora_banners,
  public.lenora_documents,
  public.lenora_feature_flags,
  public.community_posts,
  public.community_comments
TO anon;
