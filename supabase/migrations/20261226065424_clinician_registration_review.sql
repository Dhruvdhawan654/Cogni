-- Doctor onboarding and administrator review. Not exposed as client tables.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';

create table cogni_clinician_private.portal_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (length(btrim(display_name)) between 1 and 120),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table cogni_clinician_private.applications (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (length(btrim(full_name)) between 2 and 120),
  registration_number text not null check (length(btrim(registration_number)) between 2 and 100),
  licensing_authority text not null check (length(btrim(licensing_authority)) between 2 and 120),
  organization text not null check (length(btrim(organization)) between 2 and 160),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid,
  review_note text,
  check ((status='pending' and reviewed_at is null and reviewed_by is null) or
         (status<>'pending' and reviewed_at is not null and reviewed_by is not null))
);
create index cogni_applications_status_time_idx on cogni_clinician_private.applications(status, submitted_at);
create table cogni_clinician_private.portal_audit (
  id bigint generated always as identity primary key,
  actor_id uuid not null,
  action text not null check (action in ('approve','reject','assign','revoke')),
  clinician_id uuid not null,
  patient_id uuid,
  detail text,
  occurred_at timestamptz not null default now()
);
alter table cogni_clinician_private.portal_admins enable row level security;
alter table cogni_clinician_private.applications enable row level security;
alter table cogni_clinician_private.portal_audit enable row level security;
revoke all on table cogni_clinician_private.portal_admins, cogni_clinician_private.applications,
  cogni_clinician_private.portal_audit from public, anon, authenticated;
revoke all on sequence cogni_clinician_private.portal_audit_id_seq from public, anon, authenticated;

-- Never use self-editable Auth metadata to authorize a doctor or administrator.
create function cogni_clinician_private.verified(p_uid uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from auth.users u where u.id = p_uid and u.email_confirmed_at is not null and u.is_anonymous is not true and nullif(btrim(u.email),'') is not null);
$$;
-- Require evidence of the email confirmation flow for self-registered applicants.
-- An Auth auto-confirmed signup without a confirmation email cannot apply.
create function cogni_clinician_private.confirmed_signup(p_uid uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select cogni_clinician_private.verified(p_uid) and exists(
    select 1 from auth.users u where u.id=p_uid and u.confirmation_sent_at is not null
      and u.email_confirmed_at >= u.confirmation_sent_at
  );
$$;
create function cogni_clinician_private.is_portal_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from cogni_clinician_private.portal_admins a where a.user_id = (select auth.uid())
    and a.is_active and cogni_clinician_private.verified(a.user_id)
    and not exists(select 1 from public.profiles p where p.id = a.user_id)
    and not exists(select 1 from cogni_clinician_private.clinicians c where c.user_id = a.user_id));
$$;
revoke all on function cogni_clinician_private.verified(uuid), cogni_clinician_private.confirmed_signup(uuid), cogni_clinician_private.is_portal_admin() from public, anon, authenticated;

create function cogni_clinician_private.portal_status()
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
    'submitted_at',app.submitted_at,'review_note',case when app.status='rejected' then app.review_note else null end));
end;
$$;

create function cogni_clinician_private.submit_application(p_name text,p_registration text,p_authority text,p_organization text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare caller uuid := auth.uid();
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
  insert into cogni_clinician_private.applications(user_id,full_name,registration_number,licensing_authority,organization)
    values(caller,btrim(p_name),btrim(p_registration),btrim(p_authority),btrim(p_organization))
    on conflict (user_id) do nothing;
  return cogni_clinician_private.portal_status();
end;
$$;

-- Administrators see professional application data and assignment IDs, not clinical data.
create function cogni_clinician_private.admin_overview()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not cogni_clinician_private.is_portal_admin() then raise exception 'Administrator access required' using errcode='42501'; end if;
  return jsonb_build_object(
    'applications',coalesce((select jsonb_agg(jsonb_build_object('id',a.user_id,'full_name',a.full_name,'email',u.email,
      'registration_number',a.registration_number,'licensing_authority',a.licensing_authority,'organization',a.organization,
      'status',a.status,'submitted_at',a.submitted_at,'reviewed_at',a.reviewed_at,'review_note',a.review_note)
      order by (a.status='pending') desc,a.submitted_at desc)
      from cogni_clinician_private.applications a join auth.users u on u.id=a.user_id),'[]'::jsonb),
    'clinicians',coalesce((select jsonb_agg(jsonb_build_object('id',c.user_id,'name',c.display_name) order by c.display_name)
      from cogni_clinician_private.clinicians c where c.is_active and cogni_clinician_private.verified(c.user_id)),'[]'::jsonb),
    'assignments',coalesce((select jsonb_agg(jsonb_build_object('clinician_id',d.doctor_id,'patient_id',d.patient_id,'assigned_at',d.created_at) order by d.created_at desc)
      from public.doctor_patients d where d.revoked_at is null),'[]'::jsonb));
end;
$$;

create function cogni_clinician_private.review_application(p_applicant uuid,p_decision text,p_verified boolean,p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare caller uuid := auth.uid(); app cogni_clinician_private.applications%rowtype;
begin
  if not cogni_clinician_private.is_portal_admin() then raise exception 'Administrator access required' using errcode='42501'; end if;
  if p_decision is null or p_decision not in ('approve','reject') or length(coalesce(p_note,''))>400 then
    raise exception 'Invalid review decision' using errcode='22023'; end if;
  if p_applicant=caller then raise exception 'Cannot review your own account' using errcode='42501'; end if;
  select * into app from cogni_clinician_private.applications where user_id=p_applicant and status='pending' for update;
  if not found then raise exception 'Application is no longer pending' using errcode='22023'; end if;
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
    values(caller,p_decision,p_applicant,case when p_decision='approve' then 'Professional credentials checked by administrator' else 'Rejected' end);
end;
$$;

create function cogni_clinician_private.manage_assignment(p_doctor uuid,p_patient uuid,p_action text,p_consent_ref text)
returns void language plpgsql security definer set search_path = '' as $$
declare caller uuid := auth.uid();
begin
  if not cogni_clinician_private.is_portal_admin() then raise exception 'Administrator access required' using errcode='42501'; end if;
  if p_doctor is null or p_patient is null or p_doctor=p_patient or p_action is null or p_action not in ('assign','revoke') then
    raise exception 'Invalid assignment' using errcode='22023'; end if;
  if p_action='assign' then
    if p_consent_ref is null or length(btrim(p_consent_ref)) not between 3 and 160 then
      raise exception 'Record an authorization or consent reference first' using errcode='22023'; end if;
    if not exists(select 1 from cogni_clinician_private.clinicians c where c.user_id=p_doctor and c.is_active
      and cogni_clinician_private.verified(c.user_id))
      or not exists(select 1 from public.profiles where id=p_patient)
      or not exists(select 1 from auth.users where id=p_patient)
      or exists(select 1 from cogni_clinician_private.clinicians where user_id=p_patient)
      or exists(select 1 from cogni_clinician_private.portal_admins where user_id=p_patient)
      or exists(select 1 from cogni_clinician_private.applications where user_id=p_patient)
    then raise exception 'An active clinician and existing patient account are required' using errcode='22023'; end if;
    insert into public.doctor_patients(doctor_id,patient_id) values(p_doctor,p_patient)
      on conflict (doctor_id,patient_id) do update set revoked_at=null,created_at=now() where doctor_patients.revoked_at is not null;
    if not found then raise exception 'Patient already assigned' using errcode='22023'; end if;
  else
    update public.doctor_patients set revoked_at=now() where doctor_id=p_doctor and patient_id=p_patient and revoked_at is null;
    if not found then raise exception 'No active assignment found' using errcode='22023'; end if;
  end if;
  insert into cogni_clinician_private.portal_audit(actor_id,action,clinician_id,patient_id,detail)
    values(caller,p_action,p_doctor,p_patient,case when p_action='assign' then btrim(p_consent_ref) else null end);
end;
$$;

-- Narrow public invoker endpoints; private functions explicitly authorize every caller.
revoke all on function cogni_clinician_private.portal_status(), cogni_clinician_private.submit_application(text,text,text,text),
  cogni_clinician_private.admin_overview(), cogni_clinician_private.review_application(uuid,text,boolean,text),
  cogni_clinician_private.manage_assignment(uuid,uuid,text,text) from public, anon, authenticated;
grant execute on function cogni_clinician_private.portal_status(), cogni_clinician_private.submit_application(text,text,text,text),
  cogni_clinician_private.admin_overview(), cogni_clinician_private.review_application(uuid,text,boolean,text),
  cogni_clinician_private.manage_assignment(uuid,uuid,text,text) to authenticated;

create function public.cogni_portal_status() returns jsonb language sql stable security invoker set search_path='' as $$ select cogni_clinician_private.portal_status(); $$;
create function public.cogni_submit_application(p_name text,p_registration text,p_authority text,p_organization text) returns jsonb language sql security invoker set search_path='' as $$ select cogni_clinician_private.submit_application(p_name,p_registration,p_authority,p_organization); $$;
create function public.cogni_admin_overview() returns jsonb language sql stable security invoker set search_path='' as $$ select cogni_clinician_private.admin_overview(); $$;
create function public.cogni_review_application(p_applicant uuid,p_decision text,p_verified boolean,p_note text) returns void language sql security invoker set search_path='' as $$ select cogni_clinician_private.review_application(p_applicant,p_decision,p_verified,p_note); $$;
create function public.cogni_manage_assignment(p_doctor uuid,p_patient uuid,p_action text,p_consent_ref text) returns void language sql security invoker set search_path='' as $$ select cogni_clinician_private.manage_assignment(p_doctor,p_patient,p_action,p_consent_ref); $$;
revoke all on function public.cogni_portal_status(),public.cogni_submit_application(text,text,text,text),public.cogni_admin_overview(),public.cogni_review_application(uuid,text,boolean,text),public.cogni_manage_assignment(uuid,uuid,text,text) from public, anon, authenticated;
grant execute on function public.cogni_portal_status(),public.cogni_submit_application(text,text,text,text),public.cogni_admin_overview(),public.cogni_review_application(uuid,text,boolean,text),public.cogni_manage_assignment(uuid,uuid,text,text) to authenticated;
commit;
