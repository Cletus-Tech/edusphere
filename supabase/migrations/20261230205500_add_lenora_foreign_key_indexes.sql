CREATE INDEX IF NOT EXISTS lenora_app_settings_updated_by_idx
  ON public.lenora_app_settings (updated_by);
CREATE INDEX IF NOT EXISTS lenora_banners_updated_by_idx
  ON public.lenora_banners (updated_by);
CREATE INDEX IF NOT EXISTS lenora_cbt_malpractice_reviewed_by_idx
  ON public.lenora_cbt_malpractice_incidents (reviewed_by);
CREATE INDEX IF NOT EXISTS lenora_education_monitor_runs_source_idx
  ON public.lenora_education_monitor_runs (source_id);
CREATE INDEX IF NOT EXISTS lenora_education_sources_institution_idx
  ON public.lenora_education_sources (institution_id);
CREATE INDEX IF NOT EXISTS lenora_feature_flags_updated_by_idx
  ON public.lenora_feature_flags (updated_by);
CREATE INDEX IF NOT EXISTS lenora_notifications_actor_idx
  ON public.lenora_notifications (actor_id);
