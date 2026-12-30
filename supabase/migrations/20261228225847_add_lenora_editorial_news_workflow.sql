alter table public.academic_news
  add column if not exists editorial_status text not null default 'pending_review',
  add column if not exists editorial_summary text,
  add column if not exists source_excerpt text,
  add column if not exists source_published_at timestamptz,
  add column if not exists reviewed_by uuid,
  add column if not exists reviewed_at timestamptz,
  add column if not exists editorial_notes text;
alter table public.academic_news
  drop constraint if exists academic_news_editorial_status_check;
alter table public.academic_news
  add constraint academic_news_editorial_status_check
  check (editorial_status in ('pending_review','approved','rejected'));
create index if not exists academic_news_editorial_review_idx
  on public.academic_news (editorial_status, created_at desc);
