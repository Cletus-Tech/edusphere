-- Admin-managed home billboard media and presentation settings.
alter table public.lenora_banners
  add column if not exists media_type text not null default 'image',
  add column if not exists media_url text,
  add column if not exists subtitle text,
  add column if not exists text_animation text not null default 'fade',
  add column if not exists transition_style text not null default 'fade',
  add column if not exists color_preset text not null default 'navy',
  add column if not exists text_color text not null default '#FFFFFF',
  add column if not exists overlay_opacity numeric not null default 0.35,
  add column if not exists duration_seconds integer not null default 6;

alter table public.lenora_banners alter column image_url set default '';

alter table public.lenora_banners drop constraint if exists lenora_banners_media_type_check;
alter table public.lenora_banners
  add constraint lenora_banners_media_type_check
  check (media_type in ('image', 'video', 'text'));
alter table public.lenora_banners drop constraint if exists lenora_banners_overlay_opacity_check;
alter table public.lenora_banners
  add constraint lenora_banners_overlay_opacity_check
  check (overlay_opacity >= 0 and overlay_opacity <= 0.9);
alter table public.lenora_banners drop constraint if exists lenora_banners_duration_seconds_check;
alter table public.lenora_banners
  add constraint lenora_banners_duration_seconds_check
  check (duration_seconds between 3 and 30);
alter table public.lenora_banners drop constraint if exists lenora_banners_text_animation_check;
alter table public.lenora_banners
  add constraint lenora_banners_text_animation_check
  check (text_animation in ('fade', 'slide', 'scale', 'type'));
alter table public.lenora_banners drop constraint if exists lenora_banners_transition_style_check;
alter table public.lenora_banners
  add constraint lenora_banners_transition_style_check
  check (transition_style in ('fade', 'slide', 'scale'));
alter table public.lenora_banners drop constraint if exists lenora_banners_color_preset_check;
alter table public.lenora_banners
  add constraint lenora_banners_color_preset_check
  check (color_preset in ('navy', 'ocean', 'emerald', 'royal', 'sunset', 'mono'));
