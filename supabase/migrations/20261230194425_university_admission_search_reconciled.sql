-- Normalized university admission criteria and flexible university search.
-- Idempotent: the table and policies may already exist in the live project.

create table if not exists public.academic_admission_criteria (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.academic_institutions(id) on delete cascade,
  programme_id uuid null references public.academic_programmes(id) on delete cascade,
  admission_session text not null,
  criteria_scope text not null default 'programme'
    check (criteria_scope in ('institution', 'programme')),
  jamb_minimum_score integer null check (jamb_minimum_score between 0 and 400),
  historical_cutoff_score integer null check (historical_cutoff_score between 0 and 400),
  cutoff_type text null check (cutoff_type is null or cutoff_type in ('general', 'departmental_merit', 'catchment', 'el_ds', 'screening_aggregate', 'other')),
  post_utme_required boolean null,
  screening_method text null,
  utme_subject_requirements jsonb not null default '[]'::jsonb,
  olevel_requirements jsonb not null default '[]'::jsonb,
  additional_requirements text null,
  source_url text null,
  source_name text null,
  source_published_at date null,
  verification_status text not null default 'unverified'
    check (verification_status in ('unverified', 'verified', 'disputed', 'outdated')),
  published boolean not null default false,
  notes text null,
  created_by uuid null references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint academic_admission_criteria_scope_check
    check ((criteria_scope = 'institution' and programme_id is null) or
           (criteria_scope = 'programme' and programme_id is not null))
);

create unique index if not exists academic_admission_criteria_session_unique
  on public.academic_admission_criteria
  (institution_id, coalesce(programme_id, '00000000-0000-0000-0000-000000000000'::uuid),
   admission_session, criteria_scope, coalesce(cutoff_type, ''));

create index if not exists academic_admission_criteria_lookup_idx
  on public.academic_admission_criteria (institution_id, admission_session, published);

alter table public.academic_admission_criteria enable row level security;

drop policy if exists academic_admission_criteria_admin_manage on public.academic_admission_criteria;
create policy academic_admission_criteria_admin_manage
  on public.academic_admission_criteria for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')))
  with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('admin','super_admin')));

drop policy if exists academic_admission_criteria_public_read on public.academic_admission_criteria;
create policy academic_admission_criteria_public_read
  on public.academic_admission_criteria for select to anon, authenticated
  using (
    published and verification_status = 'verified'
    and exists (
      select 1 from public.academic_institutions i
      where i.id = academic_admission_criteria.institution_id
        and i.published and i.verification_status = 'verified'
    )
  );

grant select on public.academic_admission_criteria to anon, authenticated;
grant insert, update, delete on public.academic_admission_criteria to authenticated;

create or replace function public.search_university_programmes(
  search_text text,
  ownership_filter text default null
)
returns table (
  institution_id uuid,
  institution_name text,
  institution_type text,
  ownership_type text,
  state_region text,
  official_website text,
  programme_id uuid,
  programme_name text,
  department_name text,
  admission_criteria jsonb
)
language sql
stable
set search_path = public
as $function$
  with terms as (
    select array(
      select lower(trim(t))
      from unnest(string_to_array(trim(regexp_replace(coalesce(search_text,''), '[[:space:]]+', ' ', 'g')), ' ')) as t
      where trim(t) <> ''
    ) as words
  )
  select
    i.id, i.name, i.institution_type, i.ownership_type, i.state_region,
    i.official_website, p.id, p.name, d.name,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'admission_session', c.admission_session,
        'criteria_scope', c.criteria_scope,
        'jamb_minimum_score', c.jamb_minimum_score,
        'historical_cutoff_score', c.historical_cutoff_score,
        'cutoff_type', c.cutoff_type,
        'post_utme_required', c.post_utme_required,
        'screening_method', c.screening_method,
        'utme_subject_requirements', c.utme_subject_requirements,
        'olevel_requirements', c.olevel_requirements,
        'additional_requirements', c.additional_requirements,
        'source_url', c.source_url,
        'source_name', c.source_name,
        'verification_status', c.verification_status
      ) order by c.admission_session desc)
      from public.academic_admission_criteria c
      where c.institution_id = i.id
        and (c.programme_id = p.id or c.programme_id is null)
        and c.published = true and c.verification_status = 'verified'
    ), '[]'::jsonb)
  from public.academic_institutions i
  left join public.academic_programmes p
    on p.institution_id = i.id and p.published = true
   and exists (select 1 from public.academic_departments pd where pd.id = p.department_id and pd.published = true)
  left join public.academic_departments d
    on d.id = p.department_id and d.published = true
  cross join terms t
  where i.published = true and i.verification_status = 'verified'
    and (ownership_filter is null or lower(i.ownership_type) = lower(ownership_filter))
    and (
      cardinality(t.words) = 0
      or not exists (
        select 1 from unnest(t.words) w
        where not (
          lower(i.name || ' ' || coalesce(i.slug,'') || ' ' ||
                coalesce(p.name,'') || ' ' || coalesce(p.slug,'') || ' ' ||
                coalesce(d.name,'') || ' ' || coalesce(d.slug,'') || ' ' ||
                coalesce(i.state_region,'')) like '%' || w || '%'
          or (
            w in ('requirement','requirements','admission','cutoff','cut-off','jamb','utme','olevel','o-level','screening')
            and exists (
              select 1 from public.academic_admission_criteria ac
              where ac.institution_id = i.id
                and (ac.programme_id = p.id or ac.programme_id is null)
                and ac.published = true and ac.verification_status = 'verified'
            )
          )
          or exists (
            select 1 from public.academic_admission_criteria ac
            where ac.institution_id = i.id
              and (ac.programme_id = p.id or (p.id is null and ac.programme_id is null))
              and ac.published = true and ac.verification_status = 'verified'
              and lower(to_jsonb(ac)::text) like '%' || w || '%'
          )
        )
      )
    )
  order by i.name, p.name
  limit 250;
$function$;

grant execute on function public.search_university_programmes(text, text) to anon, authenticated;
