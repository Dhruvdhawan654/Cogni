export type Domain = 'memory' | 'attention' | 'processing_speed' | 'unclassified'
export type Patient = {
  id: string
  name: string
  age: number | null
  assigned_at: string
  last_session_at: string | null
}
export type TrainingSession = {
  id: string
  patient_id: string
  game_type: string
  skill_domain: Domain
  accuracy_pct: number | null
  duration_seconds: number | null
  difficulty: number | null
  completed_at: string
}
export type Snapshot = {
  clinician: { id: string; name: string }
  patients: Patient[]
  sessions: TrainingSession[]
}
export type Period = 7 | 30 | 90
export type PatientStatus = 'Active recently' | 'Needs follow-up' | 'No sessions'
