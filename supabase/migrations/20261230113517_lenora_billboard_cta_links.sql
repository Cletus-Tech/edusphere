-- Configurable call-to-action text and external destinations for billboard slides.
alter table public.lenora_banners
  add column if not exists external_url text,
  add column if not exists cta_label text not null default 'Explore';

alter table public.lenora_banners
  drop constraint if exists lenora_banners_cta_label_length_check;
alter table public.lenora_banners
  add constraint lenora_banners_cta_label_length_check
  check (char_length(cta_label) between 1 and 32);

alter table public.lenora_banners
  drop constraint if exists lenora_banners_external_url_check;
alter table public.lenora_banners
  add constraint lenora_banners_external_url_check
  check (external_url is null or external_url ~* '^https?://');

-- Optional second action button for each billboard slide.
alter table public.lenora_banners
  add column if not exists secondary_cta_label text,
  add column if not exists secondary_external_url text,
  add column if not exists secondary_deep_link text;

alter table public.lenora_banners
  drop constraint if exists lenora_banners_secondary_cta_label_length_check;
alter table public.lenora_banners
  add constraint lenora_banners_secondary_cta_label_length_check
  check (secondary_cta_label is null or char_length(secondary_cta_label) between 1 and 32);

alter table public.lenora_banners
  drop constraint if exists lenora_banners_secondary_external_url_check;
alter table public.lenora_banners
  add constraint lenora_banners_secondary_external_url_check
  check (secondary_external_url is null or secondary_external_url ~* '^https?://');
