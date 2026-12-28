-- Admin-assisted password recovery. Secrets are stored only as SHA-256 hashes.
create table if not exists public.password_recovery_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  email text not null,
  display_name text,
  request_secret_hash text not null,
  status text not null default 'pending'
    check (status in ('pending','needs_info','approved','rejected','completed','expired')),
  student_message text,
  admin_message text,
  verification_questions text,
  verification_response text,
  recovery_token_hash text,
  recovery_expires_at timestamptz,
  attempts integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz
);
create index if not exists password_recovery_requests_status_created_idx
  on public.password_recovery_requests(status, created_at desc);
create index if not exists password_recovery_requests_user_created_idx
  on public.password_recovery_requests(user_id, created_at desc);
alter table public.password_recovery_requests enable row level security;
revoke all on public.password_recovery_requests from anon, authenticated;
grant all on public.password_recovery_requests to service_role;
