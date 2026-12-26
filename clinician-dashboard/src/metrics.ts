import type { Patient, TrainingSession, Period, PatientStatus } from './types'

export const DAY = 86_400_000
export const DOMAINS = { memory: 'Memory', attention: 'Attention', processing_speed: 'Processing speed', unclassified: 'Unclassified' } as const

export function inPeriod(sessions: TrainingSession[], days: Period, now = Date.now()) {
  const start = new Date(now)
  start.setHours(0, 0, 0, 0)
  start.setDate(start.getDate() - (days - 1))
  return sessions.filter(s => {
    const timestamp = Date.parse(s.completed_at)
    return Number.isFinite(timestamp) && timestamp >= start.getTime() && timestamp <= now
  })
}

export function meanAccuracy(sessions: TrainingSession[]): number | null {
  const valid = sessions.map(s => s.accuracy_pct).filter((v): v is number => typeof v === 'number' && Number.isFinite(v) && v >= 0 && v <= 100)
  return valid.length ? valid.reduce((total, v) => total + v, 0) / valid.length : null
}

export function patientStatus(patient: Patient, now = Date.now()): PatientStatus {
  if (!patient.last_session_at || !Number.isFinite(Date.parse(patient.last_session_at))) return 'No sessions'
  return now - Date.parse(patient.last_session_at) > 7 * DAY ? 'Needs follow-up' : 'Active recently'
}

export function needsFollowUp(patient: Patient, now = Date.now()): boolean {
  // Allow a full seven-day onboarding window for new assignments.
  const assigned = Date.parse(patient.assigned_at)
  const last = Date.parse(patient.last_session_at ?? '')
  const baseline = Math.max(Number.isFinite(assigned) ? assigned : 0, Number.isFinite(last) ? last : 0)
  return baseline > 0 && now - baseline > 7 * DAY
}

export function dailyActivity(sessions: TrainingSession[], days: Period, now = Date.now()) {
  const start = new Date(now)
  start.setHours(0, 0, 0, 0)
  const result: { key: string; label: string; count: number }[] = []
  const counts = new Map<string, number>()
  const localKey = (d: Date) => [d.getFullYear(), d.getMonth() + 1, d.getDate()].join('-')
  for (const s of inPeriod(sessions, days, now)) {
    const key = localKey(new Date(s.completed_at))
    counts.set(key, (counts.get(key) ?? 0) + 1)
  }
  for (let i = days - 1; i >= 0; i--) {
    const day = new Date(start)
    day.setDate(day.getDate() - i)
    const key = localKey(day)
    result.push({ key, label: day.toLocaleDateString('en', { month: 'short', day: 'numeric' }), count: counts.get(key) ?? 0 })
  }
  return result
}

export function initials(name: string) {
  return name.trim().split(/\s+/).filter(Boolean).slice(0, 2).map(x => x[0]?.toUpperCase()).join('') || 'P'
}
export function formatDate(date: string | null) {
  if (!date || !Number.isFinite(Date.parse(date))) return '—'
  return new Date(date).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' })
}
export function formatAccuracy(value: number | null) {
  return value === null ? '—' : Math.round(value) + '%'
}
