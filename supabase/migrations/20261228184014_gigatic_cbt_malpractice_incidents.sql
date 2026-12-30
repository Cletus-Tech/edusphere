-- Gigatic CBT malpractice incident queue.
-- Candidate writes are deliberately routed through the authenticated Edge Function;
-- direct client INSERT is not granted.
create table if not exists public.lenora_cbt_malpractice_incidents (
  id uuid primary key default gen_random_uuid(),
  session_id text not null,
  exam_id text not null,
  candidate_id uuid not null references auth.users(id) on delete cascade,
  event_type text not null check (event_type in ('face_missing', 'multiple_faces', 'camera_interrupted', 'candidate_report')),
  severity text not null default 'critical' check (severity in ('warning', 'critical')),
  details jsonb not null default '{}'::jsonb,
  candidate_explanation text,
  status text not null default 'pending_review' check (status in ('pending_review', 'under_review', 'cleared', 'confirmed')),
  detected_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id),
  admin_notes text,
  created_at timestamptz not null default now()
);

create index if not exists lenora_cbt_malpractice_candidate_idx
  on public.lenora_cbt_malpractice_incidents(candidate_id, detected_at desc);
create index if not exists lenora_cbt_malpractice_status_idx
  on public.lenora_cbt_malpractice_incidents(status, detected_at desc);
create index if not exists lenora_cbt_malpractice_session_idx
  on public.lenora_cbt_malpractice_incidents(session_id);

alter table public.lenora_cbt_malpractice_incidents enable row level security;

revoke all on public.lenora_cbt_malpractice_incidents from anon, authenticated;
grant select on public.lenora_cbt_malpractice_incidents to authenticated;
grant update (candidate_explanation) on public.lenora_cbt_malpractice_incidents to authenticated;
revoke update (status, reviewed_at, reviewed_by, admin_notes) on public.lenora_cbt_malpractice_incidents from authenticated;

drop policy if exists "Candidates read own malpractice incidents" on public.lenora_cbt_malpractice_incidents;
create policy "Candidates read own malpractice incidents"
  on public.lenora_cbt_malpractice_incidents for select to authenticated
  using (candidate_id = (select auth.uid()));

drop policy if exists "Admins read all malpractice incidents" on public.lenora_cbt_malpractice_incidents;
create policy "Admins read all malpractice incidents"
  on public.lenora_cbt_malpractice_incidents for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('admin', 'super_admin')
  ));

drop policy if exists "Candidates submit own incident explanation" on public.lenora_cbt_malpractice_incidents;
create policy "Candidates submit own incident explanation"
  on public.lenora_cbt_malpractice_incidents for update to authenticated
  using (candidate_id = (select auth.uid()) and status = 'pending_review')
  with check (candidate_id = (select auth.uid()) and status = 'pending_review');

drop policy if exists "Admins manage malpractice incidents" on public.lenora_cbt_malpractice_incidents;
create policy "Admins manage malpractice incidents"
  on public.lenora_cbt_malpractice_incidents for update to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('admin', 'super_admin')
  ))
  with check (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('admin', 'super_admin')
  ));

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'lenora_cbt_malpractice_incidents'
  ) then
    alter publication supabase_realtime add table public.lenora_cbt_malpractice_incidents;
  end if;
end $$;
