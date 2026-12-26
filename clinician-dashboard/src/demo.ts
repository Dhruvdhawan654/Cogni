import type { Snapshot, TrainingSession, Domain } from './types'

// Fictional data only. Demo mode is opt-in and never queries/writes to Supabase.
export function demoSnapshot(now = Date.now()): Snapshot {
  const names = ['Aarav Sample', 'Meera Sample', 'Rohan Sample', 'Sara Sample', 'Kabir Sample', 'Nisha Sample', 'Dev Sample', 'Anaya Sample']
  const ages = [68, 62, 74, 57, 65, 71, 59, 67]
  const offsets = [1, 0, 3, 2, 12, 9, 4, null]
  const domains: Domain[] = ['memory', 'attention', 'processing_speed']
  const games = ['Sequence recall', 'Target detection', 'Symbol sorting']
  const time = (days: number) => new Date(now - days * 86400000 - 3600000).toISOString()
  const sessions: TrainingSession[] = []
  const patients = names.map((name, i) => {
    const offset = offsets[i]
    if (offset !== null) {
      for (let j = 0; j < 9 - i % 3; j++) {
        const d = domains[(i + j) % domains.length]
        sessions.push({
          id: 'demo-s-' + i + '-' + j, patient_id: 'demo-p-' + i,
          game_type: games[(i + j) % games.length], skill_domain: d,
          accuracy_pct: Math.min(98, 66 + (i * 7 + j * 3) % 29),
          duration_seconds: 190 + (i * 29 + j * 37) % 240,
          difficulty: 1 + (i + j) % 4, completed_at: time(offset + j * 3)
        })
      }
    }
    return { id: 'demo-p-' + i, name, age: ages[i], assigned_at: time(45 + i), last_session_at: offset === null ? null : time(offset) }
  })
  return { clinician: { id: 'demo-clinician', name: 'Dr. Demo' }, patients, sessions: sessions.sort((a, b) => Date.parse(b.completed_at) - Date.parse(a.completed_at)) }
}
