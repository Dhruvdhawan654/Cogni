import { describe, expect, it } from 'vitest'
import { dailyActivity, formatAccuracy, inPeriod, meanAccuracy, needsFollowUp, patientStatus, DAY } from './metrics'
import { demoSnapshot } from './demo'
import { normalizeSnapshot } from './backend'
import type { TrainingSession } from './types'
const now = new Date('2026-12-26T12:00:00+05:30').getTime()
const sample = demoSnapshot(now)
describe('clinical training metrics', () => {
  it('derives demo figures from fictional sessions', () => {
    expect(sample.patients).toHaveLength(8)
    expect(sample.sessions.length).toBeGreaterThan(0)
    expect(sample.patients.every(p => p.id.startsWith('demo-'))).toBe(true)
    expect(inPeriod(sample.sessions, 7, now).length).toBeLessThan(inPeriod(sample.sessions, 30, now).length)
  })
  it('does not report accuracy when there are no sessions', () => {
    expect(meanAccuracy([])).toBeNull()
    expect(formatAccuracy(null)).toBe('—')
  })
  it('averages sessions and adds consistently to daily totals', () => {
    const sessions = inPeriod(sample.sessions, 30, now)
    expect(dailyActivity(sessions, 30, now).reduce((n, d) => n + d.count, 0)).toBe(sessions.length)
    expect(dailyActivity(sessions, 30, now)).toHaveLength(30)
    expect(meanAccuracy(sessions)).toBeGreaterThan(0)
    expect(meanAccuracy(sessions)).toBeLessThanOrEqual(100)
  })
  it('excludes future timestamps and malformed timestamps', () => {
    const s = sample.sessions[0]
    expect(inPeriod([{ ...s, completed_at: new Date(now + DAY).toISOString() }, { ...s, completed_at: 'invalid' }], 7, now)).toEqual([])
  })
  it('separates no sessions from a seven-day inactivity reminder', () => {
    const p = { ...sample.patients[0], last_session_at: null }
    expect(patientStatus(p, now)).toBe('No sessions')
    expect(needsFollowUp({ ...p, assigned_at: new Date(now - 2 * DAY).toISOString() }, now)).toBe(false)
    expect(needsFollowUp({ ...p, assigned_at: new Date(now - 8 * DAY).toISOString() }, now)).toBe(true)
    expect(needsFollowUp({ ...p, last_session_at: new Date(now - DAY).toISOString() }, now)).toBe(false)
  })
  it('rejects malformed API payloads and drops unrelated sessions but retains missing scores', () => {
    expect(() => normalizeSnapshot({})).toThrow()
    const valid = sample.sessions[0]
    const invalid = { ...valid, id: 'invalid', accuracy_pct: null } as unknown as TrainingSession
    const normalized = normalizeSnapshot({ ...sample, sessions: [valid, { ...valid, id: 'other', patient_id: 'not-assigned' }, invalid] }).sessions
    expect(normalized).toHaveLength(2)
    expect(normalized[1].accuracy_pct).toBeNull()
    expect(meanAccuracy(normalized)).toBe(valid.accuracy_pct)
  })
})
