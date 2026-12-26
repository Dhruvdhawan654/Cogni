import { useEffect, useMemo, useState, type FormEvent } from 'react'
import type { Session } from '@supabase/supabase-js'
import {
  Activity, ArrowDown, ArrowLeft, ArrowRight, Bell, Brain, CalendarDays,
  ChartNoAxesCombined, Check, ChevronDown, ChevronRight, CircleAlert, Clock3,
  Database, Eye, EyeOff, LayoutDashboard, LockKeyhole, LogOut, Menu, RefreshCw,
  Search, ShieldCheck, Target, Users, X, type LucideIcon,
} from 'lucide-react'
import { getPortalAccess, getSnapshot, supabase, type PortalAccess } from './backend'
import { AuthForm, Applicant, Administrator, Recovery } from './Onboarding'
import { demoSnapshot } from './demo'
import { dailyActivity, DOMAINS, formatAccuracy, formatDate, inPeriod, initials, meanAccuracy, needsFollowUp, patientStatus } from './metrics'
import type { Domain, Patient, Period, Snapshot, TrainingSession } from './types'

type Page = 'overview' | 'patients' | 'activity'
const navigation: { id: Page; label: string; icon: LucideIcon }[] = [
  { id: 'overview', label: 'Overview', icon: LayoutDashboard },
  { id: 'patients', label: 'Patients', icon: Users },
  { id: 'activity', label: 'Training activity', icon: Activity },
]
const labelPeriod = (period: Period) => 'Last ' + period + ' days'

function Brand({ light = false }: { light?: boolean }) {
  return <div className={'brand' + (light ? ' light' : '')}><div className="brand-mark"><Brain size={25} strokeWidth={1.8} /></div><div><strong>CogniTrain<span>.</span></strong><small>CLINICIAN PORTAL</small></div></div>
}
function Status({ patient }: { patient: Patient }) {
  const status = patientStatus(patient)
  const kind = status === 'Active recently' ? 'active' : status === 'Needs follow-up' ? 'attention' : 'neutral'
  return <span className={'status-pill ' + kind}><span />{status}</span>
}
function PeriodSelector({ period, onChange }: { period: Period; onChange: (n: Period) => void }) {
  return <div className="period-selector" aria-label="Reporting period">{([7, 30, 90] as Period[]).map(n =>
    <button key={n} className={n === period ? 'selected' : ''} onClick={() => onChange(n)} aria-pressed={n === period}>{n} days</button>)}</div>
}
function Empty({ title, description }: { title: string; description: string }) {
  return <div className="empty"><div className="empty-icon"><Database size={22} /></div><strong>{title}</strong><p>{description}</p></div>
}
function Login({ onDemo, onSession }: { onDemo: () => void; onSession: (s: Session) => void }) {
  const [mode, setMode] = useState<'signin'|'register'|'forgot'>('signin')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [visible, setVisible] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  async function signIn(e: FormEvent) {
    e.preventDefault()
    setError('')
    if (!supabase) { setError('Supabase configuration is missing. Add the URL and publishable key in .env.local.'); return }
    setBusy(true)
    try {
      const { data, error: problem } = await supabase.auth.signInWithPassword({ email: email.trim(), password })
      if (problem || !data.session) { setError('Unable to sign in. Check your credentials or contact your administrator.'); return }
      onSession(data.session)
    } catch { setError('Unable to connect. Please check your internet connection and try again.') }
    finally { setBusy(false) }
  }
  return <main className="login-layout">
    <section className="login-hero">
      <Brand light />
      <div className="hero-content">
        <div className="hero-icon"><Brain size={68} strokeWidth={1.25} /><div className="hero-wave"><Activity size={28} /></div></div>
        <div className="hero-kicker">COGNITIVE TRAINING, CONNECTED</div>
        <h1>Better visibility.<br />More informed care.</h1>
        <p>Follow your assigned patients' cognitive training activity and review their exercise performance, all in one secure workspace.</p>
        <div className="hero-feature"><ShieldCheck size={19} /> Role-based access to assigned patients</div>
        <div className="hero-feature"><ChartNoAxesCombined size={19} /> Training and performance insights</div>
      </div>
      <div className="hero-footer">CogniTrain · Remote cognitive training platform</div>
    </section>
    <section className="login-panel">
      <div className="mobile-brand"><Brand /></div>
      <div className="login-box">
        {mode !== 'signin' ? <AuthForm key={mode} mode={mode} onBack={() => setMode('signin')} /> : <>
        <div className="login-icon"><LockKeyhole size={23} /></div>
        <h2>Welcome back</h2>
        <p>Sign in with your authorized clinician account.</p>
        <form onSubmit={signIn}>
          <label htmlFor="email">Email address</label>
          <input id="email" type="email" placeholder="name@clinic.com" autoComplete="username" value={email} onChange={e => setEmail(e.target.value)} required />
          <label htmlFor="password">Password</label>
          <div className="password-field"><input id="password" type={visible ? 'text' : 'password'} placeholder="Enter your password" autoComplete="current-password" value={password} onChange={e => setPassword(e.target.value)} required /><button type="button" onClick={() => setVisible(v => !v)} aria-label={visible ? 'Hide password' : 'Show password'}>{visible ? <EyeOff size={18} /> : <Eye size={18} />}</button></div>
          {error && <div role="alert" className="error-message"><CircleAlert size={18} />{error}</div>}
          <button className="primary-button login-submit" type="submit" disabled={busy}>{busy ? 'Signing in…' : 'Sign in'} <ArrowRight size={17} /></button>
        </form>
        <div className="auth-links"><button className="text-button" disabled={busy} onClick={() => setMode('register')}>Register as a doctor</button><button className="text-button" disabled={busy} onClick={() => setMode('forgot')}>Forgot password?</button></div>
        <div className="login-divider"><span>OR</span></div>
        <button onClick={onDemo} disabled={busy} className="secondary-button login-demo">Explore demo dashboard <ArrowRight size={16} /></button>
        <p className="login-note">Demo mode uses fictional data and does not access patient records.</p>
        <div className="security-note"><ShieldCheck size={17} /> Clinician access requires administrator approval.</div>
        </>}
      </div>
    </section>
  </main>
}
function StatCard({ label, value, description, icon: Icon, variant }: { label: string; value: string | number; description: string; icon: LucideIcon; variant: string }) {
  return <article className="stat-card"><div className="stat-top"><span>{label}</span><div className={'stat-icon ' + variant}><Icon size={19} strokeWidth={1.9} /></div></div><div className="stat-value">{value}</div><div className="stat-description">{description}</div></article>
}
function ActivityChart({ sessions, period }: { sessions: TrainingSession[]; period: Period }) {
  const days = dailyActivity(sessions, period)
  const max = Math.max(4, ...days.map(d => d.count))
  const top = Math.ceil(max / 4) * 4
  const ticks = [top, top * .75, top * .5, top * .25, 0]
  const labelModulo = period === 7 ? 1 : period === 30 ? 5 : 15
  return <section className="panel activity-panel">
    <div className="panel-heading"><div><h2>Training activity</h2><p>Completed sessions · {labelPeriod(period).toLowerCase()}</p></div><span className="chart-legend"><i /> Sessions</span></div>
    <div className="chart" aria-label={days.map(d => d.label + ': ' + d.count + ' sessions').join('; ')} role="img">
      <div className="chart-scale">{ticks.map(n => <span key={n}>{n}</span>)}</div>
      <div className="chart-area">
        <div className="chart-grid">{ticks.map(n => <div key={n} />)}</div>
        <div className="chart-bars">{days.map(d => <div className="chart-column" key={d.key} title={d.label + ': ' + d.count + ' sessions'}><div className="bar-fill" style={{ height: (d.count / top * 100) + '%' }} /></div>)}</div>
        <div className="chart-labels">{days.map((d, i) => <span key={d.key}>{i % labelModulo === 0 || i === days.length - 1 ? d.label : ''}</span>)}</div>
      </div>
    </div>
    <div className="chart-foot"><span><strong>{days.reduce((a, d) => a + d.count, 0)}</strong> completed sessions</span><span>{days.filter(d => d.count > 0).length} active days</span></div>
  </section>
}
function DomainChart({ sessions }: { sessions: TrainingSession[] }) {
  return <section className="panel domain-panel"><div className="panel-heading"><div><h2>Skill performance</h2><p>Mean exercise accuracy by domain</p></div><Target size={20} className="muted" /></div>
    <div className="domain-list">{(['memory', 'attention', 'processing_speed'] as Domain[]).map((d, i) => {
      const filtered = sessions.filter(s => s.skill_domain === d)
      const average = meanAccuracy(filtered)
      return <div className="domain-row" key={d}>
        <div className="domain-name"><span className={'domain-index domain-' + i}><Brain size={15} /></span><div><strong>{DOMAINS[d]}</strong><small>{filtered.length} {filtered.length === 1 ? 'session' : 'sessions'}</small></div><b>{formatAccuracy(average)}</b></div>
        <div className="progress-track"><div className={'progress-fill domain-color-' + i} style={{ width: (average ?? 0) + '%' }} /></div>
      </div>
    })}</div>
    <div className="insight-note"><CircleAlert size={15} /><span>{sessions.filter(s => s.skill_domain === 'unclassified').length > 0 && sessions.filter(s => s.skill_domain === 'unclassified').length + ' sessions have no catalog domain. '}Exercise scores are training metrics, not diagnostic assessments.</span></div>
  </section>
}
function PatientTable({ patients, sessions, onSelect, limit, onViewAll }: { patients: Patient[]; sessions: TrainingSession[]; onSelect: (p: Patient) => void; limit?: number; onViewAll?: () => void }) {
  const [query, setQuery] = useState('')
  const [filter, setFilter] = useState('all')
  const [sort, setSort] = useState<'recent' | 'name'>('recent')
  const filtered = patients.filter(p => p.name.toLowerCase().includes(query.toLowerCase().trim()) && (filter === 'all' || patientStatus(p) === filter))
    .sort((a, b) => sort === 'name' ? a.name.localeCompare(b.name) : (Date.parse(b.last_session_at ?? '') || 0) - (Date.parse(a.last_session_at ?? '') || 0))
  const shown = limit ? filtered.slice(0, limit) : filtered
  return <section className="panel patients-panel">
    <div className="panel-heading"><div><h2>Assigned patients</h2><p>{patients.length} patient{patients.length === 1 ? '' : 's'} under your care</p></div>{onViewAll && <button className="text-button" onClick={onViewAll}>View all <ArrowRight size={16} /></button>}</div>
    <div className="table-tools"><div className="search-field"><Search size={17} /><input aria-label="Search by patient name" placeholder="Search patients..." value={query} onChange={e => setQuery(e.target.value)} /></div><div className="filter-field"><select aria-label="Filter patients by status" value={filter} onChange={e => setFilter(e.target.value)}><option value="all">All statuses</option><option>Active recently</option><option>Needs follow-up</option><option>No sessions</option></select><ChevronDown size={15} /></div><div className="filter-field sort-filter"><select aria-label="Sort patients" value={sort} onChange={e => setSort(e.target.value as 'recent' | 'name')}><option value="recent">Last active</option><option value="name">Name</option></select><ArrowDown size={15} /></div></div>
    {shown.length ? <div className="table-scroll"><table><thead><tr><th>Patient</th><th>Status</th><th>Sessions</th><th>Avg. accuracy</th><th>Last session</th><th><span className="sr-only">Details</span></th></tr></thead><tbody>{shown.map((p, i) => {
      const own = sessions.filter(s => s.patient_id === p.id)
      return <tr key={p.id}><td><button className="patient-name" onClick={() => onSelect(p)}><span className={'avatar avatar-' + (i % 4)}>{initials(p.name)}</span><span><strong>{p.name}</strong><small>{p.age == null ? 'Age not provided' : p.age + ' years'}</small></span></button></td><td><Status patient={p} /></td><td>{own.length}</td><td><span className="accuracy-cell">{formatAccuracy(meanAccuracy(own))}</span></td><td className="muted nowrap">{formatDate(p.last_session_at)}</td><td><button onClick={() => onSelect(p)} className="icon-button" aria-label={'View details for ' + p.name}><ChevronRight size={18} /></button></td></tr>
    })}</tbody></table></div> : <Empty title={patients.length ? 'No matching patients' : 'No assigned patients'} description={patients.length ? 'Try another name or status filter.' : 'Your administrator can assign patients after obtaining appropriate authorization.'} />}
    <div className="table-footer">Showing {shown.length} of {filtered.length} patients <span>Session metrics use the selected period.</span></div>
  </section>
}
function FollowUp({ patients, onSelect }: { patients: Patient[]; onSelect: (p: Patient) => void }) {
  const flagged = patients.filter(p => needsFollowUp(p))
  return <section className="panel follow-panel"><div className="panel-heading"><div><h2>Follow-up queue</h2><p>Inactivity reminders</p></div><span className="follow-count">{flagged.length}</span></div>
    {flagged.length ? <div className="follow-list">{flagged.map(p => <button className="follow-row" key={p.id} onClick={() => onSelect(p)}><div className="follow-icon"><Clock3 size={17} /></div><div><strong>{p.name}</strong><small>{p.last_session_at ? 'Last session ' + formatDate(p.last_session_at) : 'No training sessions logged'}</small></div><ChevronRight size={16} /></button>)}</div> : <div className="quiet-state"><Check size={20} /> No activity reminders</div>}
    <div className="insight-note"><Bell size={15} /><span>Flags indicate inactivity for more than 7 days after assignment or the last session, not cognitive decline.</span></div>
  </section>
}
function SessionTable({ sessions, patients }: { sessions: TrainingSession[]; patients: Patient[] }) {
  const [domain, setDomain] = useState('all')
  const [search, setSearch] = useState('')
  const names = new Map(patients.map(p => [p.id, p.name]))
  const filtered = sessions.filter(s => (domain === 'all' || s.skill_domain === domain) && ((names.get(s.patient_id) ?? '').toLowerCase().includes(search.toLowerCase()) || s.game_type.toLowerCase().includes(search.toLowerCase())))
    .sort((a, b) => Date.parse(b.completed_at) - Date.parse(a.completed_at))
  return <section className="panel sessions-panel"><div className="panel-heading"><div><h2>Session history</h2><p>Completed exercises from assigned patients</p></div><span className="chart-legend">{filtered.length} sessions</span></div>
    <div className="table-tools"><div className="search-field"><Search size={17} /><input value={search} onChange={e => setSearch(e.target.value)} aria-label="Search sessions" placeholder="Search patient or exercise..." /></div><div className="filter-field"><select aria-label="Filter skill domain" value={domain} onChange={e => setDomain(e.target.value)}><option value="all">All domains</option>{Object.entries(DOMAINS).map(([k, v]) => <option value={k} key={k}>{v}</option>)}</select><ChevronDown size={15} /></div></div>
    {filtered.length ? <div className="table-scroll"><table><thead><tr><th>Patient</th><th>Exercise</th><th>Domain</th><th>Accuracy</th><th>Duration</th><th>Difficulty</th><th>Completed</th></tr></thead><tbody>{filtered.map(s => <tr key={s.id}><td><strong>{names.get(s.patient_id)}</strong></td><td>{s.game_type}</td><td>{DOMAINS[s.skill_domain]}</td><td><span className="accuracy-cell">{formatAccuracy(s.accuracy_pct)}</span></td><td>{s.duration_seconds === null ? '—' : Math.floor(s.duration_seconds / 60) + 'm ' + (s.duration_seconds % 60) + 's'}</td><td>{s.difficulty === null ? '—' : 'Level ' + s.difficulty}</td><td className="muted nowrap">{formatDate(s.completed_at)}</td></tr>)}</tbody></table></div> : <Empty title="No recorded sessions" description="Exercise results will appear here when the patient app records completed training sessions." />}
  </section>
}
function PatientDrawer({ patient, sessions, onClose }: { patient: Patient; sessions: TrainingSession[]; onClose: () => void }) {
  const own = sessions.filter(s => s.patient_id === patient.id)
  useEffect(() => {
    const listener = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose() }
    document.addEventListener('keydown', listener)
    return () => document.removeEventListener('keydown', listener)
  }, [onClose])
  return <div className="drawer-backdrop" onClick={onClose}><aside className="patient-drawer" role="dialog" aria-modal="true" aria-label={'Patient details: ' + patient.name} onClick={e => e.stopPropagation()}><header><div><span className="eyebrow">PATIENT OVERVIEW</span><h2>{patient.name}</h2></div><button className="icon-button" onClick={onClose} aria-label="Close patient details" autoFocus><X size={23} /></button></header><div className="drawer-body"><div className="drawer-profile"><span className="avatar avatar-0 large">{initials(patient.name)}</span><div><h3>{patient.name}</h3><p>{patient.age == null ? 'Age not provided' : patient.age + ' years'} · Assigned {formatDate(patient.assigned_at)}</p><Status patient={patient} /></div></div><div className="drawer-stats"><StatCard label="Sessions" value={own.length} description="Selected period" icon={Activity} variant="teal" /><StatCard label="Accuracy" value={formatAccuracy(meanAccuracy(own))} description="Exercise average" icon={Target} variant="blue" /></div><DomainChart sessions={own} /><div className="drawer-history"><h3>Recent sessions</h3>{own.length ? own.slice(0, 12).map(s => <div className="drawer-session" key={s.id}><div><strong>{s.game_type}</strong><small>{formatDate(s.completed_at)}{s.difficulty !== null && ' · Level ' + s.difficulty}</small></div><b>{formatAccuracy(s.accuracy_pct)}</b></div>) : <Empty title="No sessions" description="No recorded exercises in the selected period." />}</div></div></aside></div>
}
function Dashboard({ snapshot, demo, onExit, onRefresh }: { snapshot: Snapshot; demo: boolean; onExit: () => void; onRefresh: () => void }) {
  const [page, setPage] = useState<Page>('overview')
  const [period, setPeriod] = useState<Period>(30)
  const [selected, setSelected] = useState<Patient | null>(null)
  const [mobileNav, setMobileNav] = useState(false)
  const sessions = useMemo(() => inPeriod(snapshot.sessions, period), [snapshot.sessions, period])
  const active = new Set(sessions.map(s => s.patient_id)).size
  const follow = snapshot.patients.filter(p => needsFollowUp(p)).length
  const pageName = navigation.find(n => n.id === page)!.label
  const choosePage = (p: Page) => { setPage(p); setMobileNav(false) }
  return <div className="app-shell">
    {mobileNav && <div className="mobile-overlay" onClick={() => setMobileNav(false)} />}
    <aside className={'sidebar' + (mobileNav ? ' open' : '')}>
      <Brand light />
      <div className="sidebar-section"><span className="sidebar-label">WORKSPACE</span>{navigation.map(n => <button className={'nav-item' + (page === n.id ? ' active' : '')} key={n.id} onClick={() => choosePage(n.id)} aria-current={page === n.id ? 'page' : undefined}><n.icon size={20} strokeWidth={1.8} />{n.label}{page === n.id && <span className="nav-indicator" />}</button>)}</div>
      <div className="sidebar-bottom"><div className="backend-status"><span className={'connection-dot ' + (demo ? 'demo-dot' : '')} /><div><strong>{demo ? 'Demo environment' : 'Supabase connected'}</strong><small>{demo ? 'Fictional records' : 'Assigned patient access'}</small></div></div><div className="sidebar-user"><span className="clinician-avatar">{initials(snapshot.clinician.name)}</span><div><strong>{snapshot.clinician.name}</strong><small>{demo ? 'Demo clinician' : 'Clinician'}</small></div><button className="sidebar-logout" title={demo ? 'Exit demo' : 'Sign out'} aria-label={demo ? 'Exit demo' : 'Sign out'} onClick={onExit}><LogOut size={18} /></button></div></div>
    </aside>
    <main className="main-area">
      <header className="topbar"><div className="breadcrumbs"><button className="mobile-menu icon-button" onClick={() => setMobileNav(true)} aria-label="Open navigation"><Menu size={22} /></button><span>Clinician portal</span><ChevronRight size={15} /><strong>{pageName}</strong></div><div className="topbar-right"><span className="today"><CalendarDays size={16} />{new Date().toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' })}</span><button className="icon-button refresh-button" title="Refresh dashboard" aria-label="Refresh dashboard" onClick={onRefresh}><RefreshCw size={18} /></button><button className="topbar-avatar" onClick={onExit} title={demo ? 'Exit demo' : 'Sign out'} aria-label={demo ? 'Exit demo' : 'Sign out'}>{initials(snapshot.clinician.name)}</button></div></header>
      {demo && <div className="demo-banner"><span><CircleAlert size={16} /> Demo mode — fictional data, no live patient records.</span><button onClick={onExit}>Exit demo <ArrowRight size={14} /></button></div>}
      <div className="content">
        <div className="page-header"><div><div className="eyebrow">CLINICAL WORKSPACE</div><h1>{page === 'overview' ? 'Clinical overview' : page === 'patients' ? 'Assigned patients' : 'Training activity'}</h1><p>{page === 'overview' ? 'Monitor patient engagement and cognitive exercise performance.' : page === 'patients' ? 'Review the patients assigned to you and their training summaries.' : 'Explore completed cognitive exercises across your assigned patients.'}</p></div><PeriodSelector period={period} onChange={setPeriod} /></div>
        {page === 'overview' && <>
          <div className="stats-grid"><StatCard label="Assigned patients" value={snapshot.patients.length} description="Current authorized caseload" icon={Users} variant="teal" /><StatCard label="Patients trained" value={active} description={labelPeriod(period)} icon={Activity} variant="blue" /><StatCard label="Mean accuracy" value={formatAccuracy(meanAccuracy(sessions))} description="Across scored exercises" icon={Target} variant="purple" /><StatCard label="Follow-up reminders" value={follow} description="Over 7 days without training" icon={Clock3} variant="amber" /></div>
          <div className="charts-grid"><ActivityChart sessions={sessions} period={period} /><DomainChart sessions={sessions} /></div>
          <div className="lower-grid"><PatientTable patients={snapshot.patients} sessions={sessions} onSelect={setSelected} limit={5} onViewAll={() => choosePage('patients')} /><FollowUp patients={snapshot.patients} onSelect={setSelected} /></div>
        </>}
        {page === 'patients' && <><div className="page-summary"><div><Users size={19} /><strong>{snapshot.patients.length}</strong> assigned</div><div><Clock3 size={19} /><strong>{follow}</strong> follow-up reminders</div></div><PatientTable patients={snapshot.patients} sessions={sessions} onSelect={setSelected} /></>}
        {page === 'activity' && <><div className="charts-grid"><ActivityChart sessions={sessions} period={period} /><DomainChart sessions={sessions} /></div><SessionTable sessions={sessions} patients={snapshot.patients} /></>}
        <footer className="workspace-footer"><span>CogniTrain · Clinician portal</span><span><ShieldCheck size={14} /> Training metrics are not a medical diagnosis.</span></footer>
      </div>
    </main>
    {selected && <PatientDrawer patient={selected} sessions={sessions} onClose={() => setSelected(null)} />}
  </div>
}
const initialRecovery = typeof window !== 'undefined' && new URLSearchParams(window.location.hash.slice(1)).get('type') === 'recovery';
export default function App() {
  const [session, setSession] = useState<Session | null>(null)
  const [recovery,setRecovery] = useState(initialRecovery)
  const [authReady,setAuthReady] = useState(false)
  const [demo, setDemo] = useState(false)
  const [access,setAccess] = useState<{uid:string;value:PortalAccess}|null>(null)
  const [snapshot, setSnapshot] = useState<Snapshot | null>(null)
  const [error, setError] = useState('')
  const [logoutError, setLogoutError] = useState('')
  const [refresh, setRefresh] = useState(0)
  const [sample, setSample] = useState(() => demoSnapshot())
  const uid = session?.user.id
  useEffect(() => {
    if (!supabase) {setAuthReady(true);return}
    const { data } = supabase.auth.onAuthStateChange((event, current) => {
      if(event==='PASSWORD_RECOVERY') setRecovery(true)
      if(event==='SIGNED_OUT') setRecovery(false)
      setSession(current);setAuthReady(true)
    })
    return () => data.subscription.unsubscribe()
  }, [])
  useEffect(() => {
    let cancelled = false
    setAccess(null); setSnapshot(null); setError('')
    if (!uid || recovery) return
    async function load() {
      try{
        const a=await getPortalAccess()
        if(cancelled)return
        if(a.role==='clinician'){
          const value=await getSnapshot()
          if(cancelled)return
          if(value.clinician.id!==uid) throw new Error('Clinician session changed. Please sign in again.')
          setSnapshot(value)
        }
        setAccess({uid:uid!,value:a})
      }catch(e){if(!cancelled)setError(e instanceof Error?e.message:'Could not load dashboard.')}
    }
    void load()
    return () => { cancelled = true }
  }, [uid, refresh, recovery])
  async function exit() {
    if (demo) { setDemo(false); return }
    setLogoutError('')
    try {
      const result = await supabase?.auth.signOut({ scope: 'local' })
      if (result?.error) { setLogoutError('Unable to sign out. Retry or close this browser tab.'); return }
      setRecovery(false);setSession(null);setAccess(null);setSnapshot(null)
    } catch { setLogoutError('Unable to sign out. Retry or close this browser tab.') }
  }
  const retry=()=>setRefresh(x=>x+1)
  if (demo) return <Dashboard key="demo" snapshot={sample} demo onExit={exit} onRefresh={() => setSample(demoSnapshot())} />
  if(recovery&&session) return <Recovery onExit={exit}/>
  if(recovery&&!session) return <main className="state-screen"><Brand/><div className="state-card"><div className="state-icon"><LockKeyhole size={30}/></div><h1>{authReady?'Reset link unavailable':'Verifying your reset link'}</h1><p>{authReady?'The link may have expired. Request another password reset from the sign-in screen.':'Please wait.'}</p><button className="secondary-button" onClick={()=>setRecovery(false)}>Back to sign in</button></div></main>
  if (!session) return <Login onSession={setSession} onDemo={() => { setSample(demoSnapshot()); setDemo(true) }} />
  if (!access || access.uid!==uid || (access.value.role==='clinician'&&(!snapshot||snapshot.clinician.id!==uid))) return <main className="state-screen"><Brand /><div className="state-card">{error ? <><div className="state-icon failure"><CircleAlert size={30} /></div><h1>Dashboard unavailable</h1><p role="alert">{error}</p><button className="primary-button" onClick={retry}><RefreshCw size={17} /> Try again</button><button className="secondary-button" onClick={exit}><ArrowLeft size={17} /> Sign out</button>{logoutError && <p role="alert">{logoutError}</p>}</> : <><div className="spinner" /><h1>Loading your workspace</h1><p>Verifying account access and loading your workspace.</p><button className="secondary-button" onClick={exit}>Sign out</button></>}</div></main>
  return <>{logoutError && <div role="alert" className="logout-error">{logoutError}</div>}{access.value.role==='admin'?<Administrator key={uid} onExit={exit} onRefreshAccess={retry}/>:access.value.role==='clinician'&&snapshot?<Dashboard key={uid} snapshot={snapshot} demo={false} onExit={exit} onRefresh={retry}/>:<Applicant key={uid} access={access.value} onExit={exit} onRefresh={retry} onChanged={retry}/>}</>
}
