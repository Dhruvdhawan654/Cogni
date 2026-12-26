import { createClient } from '@supabase/supabase-js'
import type { Snapshot, Patient, TrainingSession } from './types'

const url = import.meta.env.VITE_SUPABASE_URL as string | undefined
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY as string | undefined
// Reject secret-style keys. The setup guide permits only a publishable key.
const configured = Boolean(url?.startsWith('https://') && key?.startsWith('sb_publishable_'))
export const supabase = configured ? createClient(url!, key!, {
  auth: { persistSession: false, autoRefreshToken: true, detectSessionInUrl: true, flowType: 'implicit' },
}) : null

export function normalizeSnapshot(value: unknown): Snapshot {
  if (!value || typeof value !== 'object') throw new Error('Invalid clinician response')
  const s = value as Snapshot
  if (!s.clinician?.id || !s.clinician?.name || !Array.isArray(s.patients) || !Array.isArray(s.sessions)) {
    throw new Error('Invalid clinician response')
  }
  const patients: Patient[] = s.patients.filter(p => p && typeof p.id === 'string' && typeof p.name === 'string')
  const allowedIds = new Set(patients.map(p => p.id))
  const numberOrNull = (v: unknown, minimum: number, maximum: number, integer = false): number | null => {
    if (v === null || v === undefined || !['number', 'string'].includes(typeof v) || (typeof v === 'string' && !v.trim())) return null
    const n = Number(v)
    return Number.isFinite(n) && n >= minimum && n <= maximum && (!integer || Number.isInteger(n)) ? n : null
  }
  const sessions: TrainingSession[] = s.sessions.filter(x =>
    x && allowedIds.has(x.patient_id) && typeof x.id === 'string' && typeof x.completed_at === 'string'
    && Number.isFinite(Date.parse(x.completed_at)) && typeof x.game_type === 'string'
  ).map(x => ({
    ...x,
    skill_domain: ['memory', 'attention', 'processing_speed'].includes(x.skill_domain) ? x.skill_domain : 'unclassified',
    accuracy_pct: numberOrNull(x.accuracy_pct, 0, 100),
    difficulty: numberOrNull(x.difficulty, 1, 32767, true),
    duration_seconds: numberOrNull(x.duration_seconds, 0, 2147483647, true),
  }))
  return { clinician: s.clinician, patients, sessions }
}

export async function getSnapshot(): Promise<Snapshot> {
  if (!supabase) throw new Error('Dashboard configuration is missing. Set the Supabase URL and publishable key.')
  const { data, error } = await supabase.rpc('cogni_clinician_snapshot')
  if (error) {
    if (error.code === '42501') throw new Error('This account is not authorized as a clinician. Ask your project administrator to enable clinician access.')
    if (error.code === 'PGRST202' || error.code === '42883') throw new Error('The clinician database API is not installed. Apply the reviewed clinician migration to your Supabase project.')
    throw new Error('Could not retrieve the clinician dashboard. Check your connection and database configuration, then retry.')
  }
  return normalizeSnapshot(data)
}


export type PortalRole = 'admin' | 'clinician' | 'apply' | 'pending' | 'rejected' | 'patient' | 'disabled' | 'verify_email'
export type PreviousApplication = {
  attempt: number; full_name: string; registration_number: string; licensing_authority: string; organization: string;
  submitted_at: string; reviewed_at: string; review_note: string | null; archived_at: string;
}
export type PortalApplication = {
  attempt: number; full_name: string; registration_number: string; licensing_authority: string; organization: string;
  submitted_at: string; reviewed_at: string | null; review_note: string | null; history: PreviousApplication[];
}
export type PortalAccess = { role: PortalRole; application?: PortalApplication }
export type Application = {
  id: string; full_name: string; email: string; registration_number: string;
  licensing_authority: string; organization: string; status: 'pending' | 'approved' | 'rejected';
  submitted_at: string; reviewed_at: string | null; review_note: string | null;
  attempt: number; history: PreviousApplication[];
}
export type AdminData = { applications: Application[]; clinicians: { id: string; name: string }[];
  assignments: { clinician_id: string; patient_id: string; assigned_at: string }[] }
export type ProfessionalDetails = { name: string; registration: string; authority: string; organization: string }

async function portalRpc<T>(name: string, args?: Record<string, unknown>): Promise<T> {
  if (!supabase) throw new Error('Supabase configuration is missing. Run npm run configure.')
  const { data, error } = await supabase.rpc(name, args)
  if (error) {
    if (error.code === '42501') throw new Error('This operation is not permitted for your account.')
    if (error.code === '22023' || error.code === '22P02') throw new Error(error.code === '22023' ? error.message : 'Check the account UID format.')
    if (error.code === 'PGRST202' || error.code === '42883') throw new Error('The onboarding database migration is missing. Contact your administrator.')
    throw new Error('Could not complete the request. Check your connection and try again.')
  }
  return data as T
}
const roles: PortalRole[] = ['admin','clinician','apply','pending','rejected','patient','disabled','verify_email']
export async function getPortalAccess(): Promise<PortalAccess> {
  const data = await portalRpc<PortalAccess>('cogni_portal_status')
  if (!data || !roles.includes(data.role)) throw new Error('Invalid access response.')
  return data
}
export const submitApplication = (d: ProfessionalDetails) => portalRpc<PortalAccess>('cogni_submit_application', {
  p_name:d.name, p_registration:d.registration, p_authority:d.authority, p_organization:d.organization
})
export const resubmitApplication = (d: ProfessionalDetails, attempt: number) => portalRpc<PortalAccess>('cogni_resubmit_application', {
  p_name:d.name, p_registration:d.registration, p_authority:d.authority, p_organization:d.organization, p_attempt:attempt
})
export async function getAdminData(): Promise<AdminData> {
  const d = await portalRpc<AdminData>('cogni_admin_overview')
  if (!d || !Array.isArray(d.applications) || !Array.isArray(d.clinicians) || !Array.isArray(d.assignments)) throw new Error('Invalid administrator response.')
  return d
}
export const reviewApplication = (id: string, decision: 'approve'|'reject', verified: boolean, note: string, attempt: number) =>
  portalRpc<void>('cogni_review_application_attempt', {p_applicant:id,p_decision:decision,p_verified:verified,p_note:note,p_attempt:attempt})
export const manageAssignment = (doctor: string, patient: string, action: 'assign'|'revoke', consent: string) =>
  portalRpc<void>('cogni_manage_assignment', {p_doctor:doctor,p_patient:patient,p_action:action,p_consent_ref:consent})
