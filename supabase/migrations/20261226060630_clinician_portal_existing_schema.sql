-- Clinician portal integration against the existing Cognitrain Supabase schema.
-- Preserve profiles, game_sessions, game_performance, game_types, adaptive_levels,
-- doctor_patients, and public.record_game_session(). No parallel session table.
-- Patient accuracy is a 0–100 percentage (confirmed by project owner).
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';

create schema cogni_clinician_private;
revoke all on schema cogni_clinician_private from public, anon, authenticated;
grant usage on schema cogni_clinician_private to authenticated;

create table cogni_clinician_private.clinicians (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (length(btrim(display_name)) between 1 and 120),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table cogni_clinician_private.clinicians enable row level security;
revoke all on table cogni_clinician_private.clinicians from public, anon, authenticated;

alter table public.doctor_patients add column revoked_at timestamptz;
-- The existing assignment table is empty at migration time. Enforce the roster.
alter table public.doctor_patients add constraint doctor_patients_clinician_fkey
  foreign key (doctor_id) references cogni_clinician_private.clinicians(user_id) on delete cascade;
alter table public.doctor_patients add constraint doctor_patients_distinct_accounts
  check (doctor_id <> patient_id);

-- Metadata for domain reporting, without touching existing session data.
alter table public.game_types add column skill_domain text
  check (skill_domain in ('memory','attention','processing_speed'));
update public.game_types set skill_domain = 'memory'
where lower(btrim(name)) in ('memory match','pattern recall','sequence memory')
  and skill_domain is null;

create index cogni_game_sessions_patient_completed_time_idx
  on public.game_sessions (patient_id, (coalesce(played_at, created_at)) desc)
  where completed is true;

create function cogni_clinician_private.is_active_clinician()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from cogni_clinician_private.clinicians c
    where c.user_id = (select auth.uid()) and c.is_active
  );
$$;
revoke all on function cogni_clinician_private.is_active_clinician() from public, anon, authenticated;
grant execute on function cogni_clinician_private.is_active_clinician() to authenticated;

-- Security fix: any existing client could self-assign by setting doctor_id to auth.uid().
-- Only trusted administrators may create, change, or revoke assignments.
drop policy doctor_patients_doctor_insert on public.doctor_patients;
drop policy doctor_patients_doctor_delete on public.doctor_patients;
alter policy doctor_patients_doctor_select on public.doctor_patients using (
  doctor_id = (select auth.uid())
  and revoked_at is null
  and (select cogni_clinician_private.is_active_clinician())
);

-- Preserve the existing patient SELECT/INSERT/UPDATE policies and existing
-- clinician selection semantics, but require authorized clinician status.
alter policy game_sessions_doctor_select on public.game_sessions using (
  (select cogni_clinician_private.is_active_clinician())
  and exists (select 1 from public.doctor_patients dp
    where dp.doctor_id = (select auth.uid()) and dp.patient_id = game_sessions.patient_id
      and dp.revoked_at is null)
);
alter policy game_performance_doctor_select on public.game_performance using (
  (select cogni_clinician_private.is_active_clinician())
  and exists (select 1 from public.doctor_patients dp
    where dp.doctor_id = (select auth.uid()) and dp.patient_id = game_performance.patient_id
      and dp.revoked_at is null)
);
alter policy adaptive_levels_doctor_select on public.adaptive_levels using (
  (select cogni_clinician_private.is_active_clinician())
  and exists (select 1 from public.doctor_patients dp
    where dp.doctor_id = (select auth.uid()) and dp.patient_id = adaptive_levels.patient_id
      and dp.revoked_at is null)
);

-- Existing projects granted clients every table privilege (including TRUNCATE).
-- Keep exactly the operations already needed by patient policies and the
-- existing SECURITY INVOKER record_game_session routine.
revoke all on table public.profiles, public.game_sessions, public.game_performance,
  public.adaptive_levels, public.game_types, public.doctor_patients from public, anon, authenticated;
grant select, insert, update on table public.profiles, public.game_sessions,
  public.game_performance, public.adaptive_levels to authenticated;
grant select on table public.game_types, public.doctor_patients to authenticated;
revoke execute on function public.record_game_session(text,integer,integer,numeric,numeric,integer,integer,integer,boolean,integer,smallint,smallint,boolean,real) from public, anon;
grant execute on function public.record_game_session(text,integer,integer,numeric,numeric,integer,integer,integer,boolean,integer,smallint,smallint,boolean,real) to authenticated;

-- Minimized, checked access to assigned patient profiles without broadening
-- the existing patient-only profile RLS. Keep privileged code in a private schema.
create function cogni_clinician_private.snapshot()
returns jsonb
language plpgsql stable security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  clinician_name text;
  result jsonb;
begin
  select c.display_name into clinician_name from cogni_clinician_private.clinicians c
  where c.user_id = caller and c.is_active;
  if caller is null or clinician_name is null then
    raise exception 'Clinician access required' using errcode = '42501';
  end if;

  with assigned as materialized (
    select p.id, coalesce(nullif(btrim(p.name), ''), 'Unnamed patient') as name,
      case when p.age between 1 and 125 then p.age else null end as age,
      dp.created_at as assigned_at
    from public.doctor_patients dp
    join public.profiles p on p.id = dp.patient_id
    where dp.doctor_id = caller and dp.revoked_at is null
  ),
  game_catalog as (
    -- Match display names and snake_case game IDs, but never invent a domain
    -- if normalized names collide or the catalog entry is unclassified.
    select lower(regexp_replace(btrim(name), '[^[:alnum:]]+', '', 'g')) as game_key,
      case when count(*) = count(skill_domain) and count(distinct skill_domain) = 1
        then min(skill_domain) else null end as skill_domain
    from public.game_types where name is not null
    group by 1
  )
  select jsonb_build_object(
    'clinician', jsonb_build_object('id', caller, 'name', clinician_name),
    'patients', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id, 'name', a.name, 'age', a.age, 'assigned_at', a.assigned_at,
        'last_session_at', (
          select max(coalesce(s.played_at, s.created_at)) from public.game_sessions s
          where s.patient_id = a.id and s.completed is true
          and coalesce(s.played_at, s.created_at) <= now()
        )
      ) order by a.name, a.id) from assigned a
    ), '[]'::jsonb),
    'sessions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id::text, 'patient_id', s.patient_id,
        'game_type', coalesce(nullif(btrim(s.game_type), ''), 'Unspecified exercise'),
        'skill_domain', coalesce(gc.skill_domain, 'unclassified'),
        'accuracy_pct', case when s.accuracy between 0 and 100 then s.accuracy else null end,
        'duration_seconds', case when s.duration_seconds >= 0 then s.duration_seconds else null end,
        'difficulty', case when s.difficulty > 0 then s.difficulty else null end,
        'completed_at', coalesce(s.played_at, s.created_at)
      ) order by coalesce(s.played_at, s.created_at) desc, s.id)
      from public.game_sessions s
      join assigned a on a.id = s.patient_id
      left join game_catalog gc on gc.game_key = lower(regexp_replace(btrim(s.game_type), '[^[:alnum:]]+', '', 'g'))
      where s.completed is true and coalesce(s.played_at, s.created_at) >= now() - interval '90 days'
        and coalesce(s.played_at, s.created_at) <= now()
    ), '[]'::jsonb)
  ) into result;
  return result;
end;
$$;
revoke all on function cogni_clinician_private.snapshot() from public, anon, authenticated;
grant execute on function cogni_clinician_private.snapshot() to authenticated;

-- Public PostgREST entry point has invoker privileges and no caller-supplied ID.
create function public.cogni_clinician_snapshot()
returns jsonb
language sql stable security invoker
set search_path = ''
as $$ select cogni_clinician_private.snapshot(); $$;
revoke all on function public.cogni_clinician_snapshot() from public, anon, authenticated;
grant execute on function public.cogni_clinician_snapshot() to authenticated;

commit;
