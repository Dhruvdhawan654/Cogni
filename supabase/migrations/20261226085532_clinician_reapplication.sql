-- Rejected clinicians may reapply with the same verified Auth account.
-- Archive complete prior rejected attempts atomically; never grant access on reapplication.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';

alter table cogni_clinician_private.applications
  add column attempt integer not null default 1 check (attempt>=1);

create table cogni_clinician_private.application_history (
  user_id uuid not null references auth.users(id) on delete cascade,
  attempt integer not null check (attempt>=1),
  full_name text not null,
  registration_number text not null,
  licensing_authority text not null,
  organization text not null,
  submitted_at timestamptz not null,
  reviewed_at timestamptz not null,
  reviewed_by uuid not null,
  review_note text,
  archived_at timestamptz not null default now(),
  primary key (user_id,attempt)
);
alter table cogni_clinician_private.application_history enable row level security;
revoke all on table cogni_clinician_private.application_history from public, anon, authenticated;

-- Invoker-only internal helper. Only the owning, authorized status/review routines call it.
create function cogni_clinician_private.previous_applications(p_uid uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'attempt',h.attempt,'full_name',h.full_name,'registration_number',h.registration_number,
    'licensing_authority',h.licensing_authority,'organization',h.organization,'submitted_at',h.submitted_at,
    'reviewed_at',h.reviewed_at,'review_note',h.review_note,'archived_at',h.archived_at
  ) order by h.attempt desc),'[]'::jsonb)
  from cogni_clinician_private.application_history h where h.user_id=p_uid;
$$;
revoke all on function cogni_clinician_private.previous_applications(uuid) from public, anon, authenticated;


create or replace function cogni_clinician_private.portal_status()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare caller uuid := auth.uid(); app cogni_clinician_private.applications%rowtype;
begin
  if caller is null then raise exception 'Sign in required' using errcode='42501'; end if;
  if not cogni_clinician_private.verified(caller) then return jsonb_build_object('role','verify_email'); end if;
  if cogni_clinician_private.is_portal_admin() then return jsonb_build_object('role','admin'); end if;
  if exists(select 1 from cogni_clinician_private.portal_admins where user_id=caller) then
    return jsonb_build_object('role','disabled');
  end if;
  if exists(select 1 from cogni_clinician_private.clinicians where user_id=caller and is_active) then
    return jsonb_build_object('role','clinician');
  end if;
  if exists(select 1 from cogni_clinician_private.clinicians where user_id=caller) then return jsonb_build_object('role','disabled'); end if;
  if exists(select 1 from public.profiles where id=caller) then return jsonb_build_object('role','patient'); end if;
  if not cogni_clinician_private.confirmed_signup(caller) then return jsonb_build_object('role','verify_email'); end if;
  select * into app from cogni_clinician_private.applications where user_id=caller;
  if not found then return jsonb_build_object('role','apply'); end if;
  if app.status='approved' then return jsonb_build_object('role','disabled'); end if;
  return jsonb_build_object('role',app.status,'application',jsonb_build_object('full_name',app.full_name,
    'submitted_at',app.submitted_at,'reviewed_at',app.reviewed_at,
    'registration_number',app.registration_number,'licensing_authority',app.licensing_authority,'organization',app.organization,
    'attempt',app.attempt,'review_note',case when app.status='rejected' then app.review_note else null end,
    'history',cogni_clinician_private.previous_applications(caller)));
end;
$$;


create function cogni_clinician_private.resubmit_application(p_name text,p_registration text,p_authority text,p_organization text,p_attempt integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare caller uuid := auth.uid(); app cogni_clinician_private.applications%rowtype;
begin
  if caller is null or not cogni_clinician_private.confirmed_signup(caller)
    or exists(select 1 from public.profiles where id=caller)
    or exists(select 1 from cogni_clinician_private.portal_admins where user_id=caller)
    or exists(select 1 from cogni_clinician_private.clinicians where user_id=caller)
  then raise exception 'A separate confirmed clinician account is required' using errcode='42501'; end if;

  if p_name is null or length(btrim(p_name)) not between 2 and 120
    or p_registration is null or length(btrim(p_registration)) not between 2 and 100
    or p_authority is null or length(btrim(p_authority)) not between 2 and 120
    or p_organization is null or length(btrim(p_organization)) not between 2 and 160
  then raise exception 'Complete all professional details' using errcode='22023'; end if;

  -- Lock the authenticated caller's own rejected row, never a client-supplied account ID.
  select * into app from cogni_clinician_private.applications where user_id=caller and status='rejected' for update;
  if not found or p_attempt is distinct from app.attempt then
    raise exception 'Application changed or is no longer rejected. Check status before resubmitting.' using errcode='22023';
  end if;

  insert into cogni_clinician_private.application_history
    (user_id,attempt,full_name,registration_number,licensing_authority,organization,submitted_at,reviewed_at,reviewed_by,review_note)
    values(caller,app.attempt,app.full_name,app.registration_number,app.licensing_authority,app.organization,
      app.submitted_at,app.reviewed_at,app.reviewed_by,app.review_note);
  update cogni_clinician_private.applications set
    full_name=btrim(p_name),registration_number=btrim(p_registration),
    licensing_authority=btrim(p_authority),organization=btrim(p_organization),
    status='pending',attempt=app.attempt+1,submitted_at=now(),reviewed_at=null,reviewed_by=null,review_note=null
    where user_id=caller;
  return cogni_clinician_private.portal_status();
end;
$$;


create or replace function cogni_clinician_private.admin_overview()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not cogni_clinician_private.is_portal_admin() then raise exception 'Administrator access required' using errcode='42501'; end if;
  return jsonb_build_object(
    'applications',coalesce((select jsonb_agg(jsonb_build_object('id',a.user_id,'full_name',a.full_name,'email',u.email,
      'registration_number',a.registration_number,'licensing_authority',a.licensing_authority,'organization',a.organization,
      'status',a.status,'submitted_at',a.submitted_at,'reviewed_at',a.reviewed_at,'review_note',a.review_note,
      'attempt',a.attempt,'history',cogni_clinician_private.previous_applications(a.user_id))
      order by (a.status='pending') desc,a.submitted_at desc)
      from cogni_clinician_private.applications a join auth.users u on u.id=a.user_id),'[]'::jsonb),
    'clinicians',coalesce((select jsonb_agg(jsonb_build_object('id',c.user_id,'name',c.display_name) order by c.display_name)
      from cogni_clinician_private.clinicians c where c.is_active and cogni_clinician_private.verified(c.user_id)),'[]'::jsonb),
    'assignments',coalesce((select jsonb_agg(jsonb_build_object('clinician_id',d.doctor_id,'patient_id',d.patient_id,'assigned_at',d.created_at) order by d.created_at desc)
      from public.doctor_patients d where d.revoked_at is null),'[]'::jsonb));
end;
$$;

create function cogni_clinician_private.review_application_attempt(p_applicant uuid,p_decision text,p_verified boolean,p_note text,p_attempt integer)
returns void language plpgsql security definer set search_path = '' as $$
declare caller uuid := auth.uid(); app cogni_clinician_private.applications%rowtype;
begin
  if not cogni_clinician_private.is_portal_admin() then raise exception 'Administrator access required' using errcode='42501'; end if;
  if p_decision is null or p_decision not in ('approve','reject') or length(coalesce(p_note,''))>400 then
    raise exception 'Invalid review decision' using errcode='22023'; end if;
  if p_applicant=caller then raise exception 'Cannot review your own account' using errcode='42501'; end if;
  select * into app from cogni_clinician_private.applications where user_id=p_applicant and status='pending' for update;
  if not found or p_attempt is distinct from app.attempt then
    raise exception 'Application changed or is no longer pending. Refresh before reviewing.' using errcode='22023';
  end if;
  if p_decision='approve' then
    if p_verified is distinct from true then raise exception 'Verify the professional credentials before approval' using errcode='22023'; end if;
    if not cogni_clinician_private.confirmed_signup(p_applicant)
      or exists(select 1 from public.profiles where id=p_applicant)
      or exists(select 1 from cogni_clinician_private.portal_admins where user_id=p_applicant)
      or exists(select 1 from cogni_clinician_private.clinicians where user_id=p_applicant)
    then raise exception 'Applicant is ineligible for enrollment' using errcode='42501'; end if;
    insert into cogni_clinician_private.clinicians(user_id,display_name) values(p_applicant,app.full_name);
  elsif nullif(btrim(p_note),'') is null then
    raise exception 'A rejection reason is required' using errcode='22023';
  end if;
  update cogni_clinician_private.applications set status=case when p_decision='approve' then 'approved' else 'rejected' end,
    reviewed_at=now(),reviewed_by=caller,review_note=nullif(btrim(p_note),'') where user_id=p_applicant;
  insert into cogni_clinician_private.portal_audit(actor_id,action,clinician_id,detail)
    values(caller,p_decision,p_applicant,format('Attempt %s: %s',app.attempt,case when p_decision='approve' then 'Professional credentials checked by administrator' else 'Rejected' end));
end;
$$;


-- Older dashboard versions can review attempt 1 only, never a newly resubmitted attempt.
create or replace function cogni_clinician_private.review_application(p_applicant uuid,p_decision text,p_verified boolean,p_note text)
returns void language sql security invoker set search_path='' as $$
  select cogni_clinician_private.review_application_attempt(p_applicant,p_decision,p_verified,p_note,1);
$$;

revoke all on function cogni_clinician_private.resubmit_application(text,text,text,text,integer),
  cogni_clinician_private.review_application_attempt(uuid,text,boolean,text,integer) from public, anon, authenticated;
grant execute on function cogni_clinician_private.resubmit_application(text,text,text,text,integer),
  cogni_clinician_private.review_application_attempt(uuid,text,boolean,text,integer) to authenticated;

create function public.cogni_resubmit_application(p_name text,p_registration text,p_authority text,p_organization text,p_attempt integer)
returns jsonb language sql security invoker set search_path='' as $$
  select cogni_clinician_private.resubmit_application(p_name,p_registration,p_authority,p_organization,p_attempt);
$$;
create function public.cogni_review_application_attempt(p_applicant uuid,p_decision text,p_verified boolean,p_note text,p_attempt integer)
returns void language sql security invoker set search_path='' as $$
  select cogni_clinician_private.review_application_attempt(p_applicant,p_decision,p_verified,p_note,p_attempt);
$$;
revoke all on function public.cogni_resubmit_application(text,text,text,text,integer),
  public.cogni_review_application_attempt(uuid,text,boolean,text,integer) from public, anon, authenticated;
grant execute on function public.cogni_resubmit_application(text,text,text,text,integer),
  public.cogni_review_application_attempt(uuid,text,boolean,text,integer) to authenticated;
commit;
