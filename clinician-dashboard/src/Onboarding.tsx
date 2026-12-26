import { useEffect, useState, type FormEvent, type ReactNode } from 'react'
import { ArrowLeft, ArrowRight, Brain, CheckCircle2, Clock3, CircleAlert, Mail, ShieldCheck, RefreshCw, LogOut, UserPlus, LockKeyhole } from 'lucide-react'
import { getAdminData, manageAssignment, reviewApplication, resubmitApplication, submitApplication, supabase, type AdminData, type Application, type PortalAccess, type PreviousApplication } from './backend'
import { formatDate } from './metrics'

const errorText = (e: unknown) => e instanceof Error ? e.message : 'Something went wrong. Please retry.'
export function Notice({ message, success = false }: { message: string; success?: boolean }) {
  return message ? <div className={success ? 'success-message' : 'error-message'} role={success ? 'status' : 'alert'}>{success ? <CheckCircle2 size={18}/> : <CircleAlert size={18}/>}<span>{message}</span></div> : null
}

function PasswordFields({ password, setPassword, confirmation, setConfirmation }: {password:string;setPassword:(v:string)=>void;confirmation:string;setConfirmation:(v:string)=>void}) {
  return <><label htmlFor="new-password">Password (at least 12 characters)</label><input type="password" id="new-password" autoComplete="new-password" minLength={12} required value={password} onChange={e=>setPassword(e.target.value)}/>
    <label htmlFor="confirm-password">Confirm password</label><input type="password" id="confirm-password" autoComplete="new-password" minLength={12} required value={confirmation} onChange={e=>setConfirmation(e.target.value)}/></>
}
export function AuthForm({ mode, onBack }: {mode:'register'|'forgot';onBack:()=>void}) {
  const [email,setEmail]=useState(''), [password,setPassword]=useState(''), [confirm,setConfirm]=useState('')
  const [busy,setBusy]=useState(false), [error,setError]=useState(''), [sent,setSent]=useState(false)
  const register=mode==='register'
  async function submit(e:FormEvent) {
    e.preventDefault(); setError('')
    if(!supabase) {setError('Dashboard configuration is missing. Run npm run configure.');return}
    if(register && (password!==confirm || password.length<12)){setError('Passwords must match and include at least 12 characters.');return}
    setBusy(true)
    try {
      const redirect=window.location.origin+'/';
      if(register){
        const {data,error:problem}=await supabase.auth.signUp({email:email.trim(),password,options:{emailRedirectTo:redirect}})
        if(problem) throw problem
        // An immediate session means the shared Auth project may have confirmation disabled.
        // No clinical permissions are granted through registration in either case.
        if(data.session) {
          // The backend status guard renders the verification-required screen.
          setError('Email confirmation is not required by this Auth configuration. Ask the project administrator to enable Confirm email before onboarding.')
          return
        }
      }else{
        const {error:problem}=await supabase.auth.resetPasswordForEmail(email.trim(),{redirectTo:redirect})
        if(problem) throw problem
      }
      setPassword('');setConfirm('');setSent(true)
    }catch{setError(register?'Unable to send the registration email. Check the address, email configuration and connection, then retry.':'Unable to request the reset. Please retry later.')}
    finally{setBusy(false)}
  }
  if(sent) return <><div className="login-icon"><Mail size={24}/></div><h2>Check your email</h2><p>{register?'If this address is eligible, you will receive a confirmation link. Open it, return here, and complete your professional application.':'If an account exists, a password reset link will be sent. Follow it to choose a new password.'}</p><button className="secondary-button login-demo" onClick={onBack}><ArrowLeft size={16}/> Back to sign in</button></>
  return <><div className="login-icon">{register?<UserPlus size={23}/>:<LockKeyhole size={23}/>}</div><h2>{register?'Create clinician account':'Reset your password'}</h2><p>{register?'First, verify your email. You will then submit your professional credentials for manual review.':'Enter the email associated with your account.'}</p><form onSubmit={submit}>
    <label htmlFor="register-email">Email address</label><input id="register-email" type="email" autoComplete="email" value={email} onChange={e=>setEmail(e.target.value)} required placeholder="name@clinic.com"/>
    {register && <PasswordFields password={password} setPassword={setPassword} confirmation={confirm} setConfirmation={setConfirm}/>}
    <Notice message={error}/><button className="primary-button login-submit" disabled={busy}>{busy?'Sending…':register?'Register and verify email':'Send reset link'}<ArrowRight size={17}/></button>
  </form><button className="text-button auth-back" onClick={onBack} disabled={busy}><ArrowLeft size={16}/> Back to sign in</button>{register&&<p className="small-note">Registration does not grant access to any patient records.</p>}</>
}

export function PortalFrame({ children, onExit, wide=false }: { children: ReactNode; onExit:()=>void; wide?:boolean }) {
  return <main className={'onboarding-shell'+(wide?' admin-shell':'')}><header className="onboarding-header"><div className="brand"><div className="brand-mark"><Brain size={25}/></div><div><strong>CogniTrain<span>.</span></strong><small>CLINICIAN PORTAL</small></div></div><button className="secondary-button" onClick={onExit}><LogOut size={17}/> Sign out</button></header><div className={wide?'admin-content':'onboarding-content'}>{children}</div></main>
}
export function Recovery({ onExit }: {onExit:()=>void}) {
  const [password,setPassword]=useState(''), [confirm,setConfirm]=useState(''), [busy,setBusy]=useState(false), [error,setError]=useState(''), [done,setDone]=useState(false)
  async function submit(e:FormEvent) {
    e.preventDefault();setError('')
    if(password!==confirm || password.length<12){setError('Passwords must match and include at least 12 characters.');return}
    setBusy(true)
    try {const r=await supabase?.auth.updateUser({password}); if(!r||r.error) throw new Error(); setPassword('');setConfirm('');setDone(true)}
    catch{setError('Password change failed. The reset link may have expired. Request another link.')}finally{setBusy(false)}
  }
  return <PortalFrame onExit={onExit}><div className="portal-card login-box"><div className="login-icon"><LockKeyhole size={24}/></div><h2>{done?'Password updated':'Choose a new password'}</h2><p>{done?'Sign out, then sign in using your new password.':'Create and confirm your new password.'}</p>{done?<button className="primary-button" onClick={onExit}>Return to sign in</button>:<form onSubmit={submit}><PasswordFields password={password} setPassword={setPassword} confirmation={confirm} setConfirmation={setConfirm}/><Notice message={error}/><button disabled={busy} className="primary-button login-submit">{busy?'Updating…':'Update password'}</button></form>}</div></PortalFrame>
}

function ApplicationHistory({ history, showCredentials=false }: {history?:PreviousApplication[];showCredentials?:boolean}) {
  if(!history?.length)return null
  return <details className="application-history">
    <summary>Previous applications ({history.length})</summary>
    <div className="history-list">{history.map(h=><article className="history-entry" key={h.attempt}>
      <div className="history-heading"><strong>Attempt {h.attempt}</strong><span className="application-badge rejected">Rejected</span></div>
      <small>Reviewed {formatDate(h.reviewed_at)}</small>
      {showCredentials&&<dl className="history-credentials"><div><dt>Name</dt><dd>{h.full_name}</dd></div><div><dt>Registration</dt><dd>{h.registration_number}</dd></div><div><dt>Licensing authority</dt><dd>{h.licensing_authority}</dd></div><div><dt>Organization</dt><dd>{h.organization}</dd></div></dl>}
      <p>{h.review_note||'No review note recorded.'}</p>
    </article>)}</div>
  </details>
}

export function Applicant({access,onExit,onRefresh,onChanged}:{access:PortalAccess;onExit:()=>void;onRefresh:()=>void;onChanged:()=>void}) {
  const [name,setName]=useState(''),[registration,setRegistration]=useState(''),[authority,setAuthority]=useState(''),[organization,setOrganization]=useState('')
  const [busy,setBusy]=useState(false),[error,setError]=useState(''),[reapplying,setReapplying]=useState(false)
  const app=access.application
  const canReapply=access.role==='rejected'&&app&&Number.isInteger(app.attempt)&&app.attempt>=1
  function startReapply(){
    if(!canReapply||!app)return
    setName(app.full_name||'');setRegistration(app.registration_number||'');setAuthority(app.licensing_authority||'');setOrganization(app.organization||'')
    setError('');setReapplying(true)
  }
  async function submit(e:FormEvent){
    e.preventDefault();setBusy(true);setError('')
    try{
      const d={name,registration,authority,organization}
      if(reapplying){
        if(!canReapply||!app)throw new Error('Your application status changed. Check status before resubmitting.')
        await resubmitApplication(d,app.attempt)
      }else{await submitApplication(d)}
      onChanged()
    }catch(e){setError(errorText(e))}finally{setBusy(false)}
  }
  const details: Record<string,{title:string;description:string}>={
    pending:{title:'Application under review',description:'Your professional credentials are awaiting administrator review. No patient information is available until you are approved and assigned patients.'},
    rejected:{title:'Application not approved',description:'Review the rejection reason, correct your professional details, and resubmit using this same account.'},
    patient:{title:'Patient account detected',description:'Please sign out and register with a separate professional email. Your patient account cannot become a clinician account.'},
    disabled:{title:'Access unavailable',description:'Your portal access is inactive. Contact the project administrator.'},
    verify_email:{title:'Verify your email',description:'Confirm your email using the signup link, then sign in again. If no confirmation email was sent, ask your administrator to enable email confirmation and check email delivery settings.'}
  }
  if(access.role==='apply'||(reapplying&&canReapply)) return <PortalFrame onExit={onExit}><div className="portal-card login-box application-form"><div className="login-icon"><UserPlus size={24}/></div><h2>{reapplying?'Correct your application':'Professional application'}</h2><p>{reapplying?'Review your details and submit a new attempt. Your previous rejection will remain in the application history.':'Provide your registration details. An administrator must independently verify them before granting clinician access.'}</p>
    {reapplying&&app&&<div className="rejection-note"><strong>Rejection reason · Attempt {app.attempt}</strong><p>{app.review_note||'No review note recorded.'}</p></div>}
    <form onSubmit={submit}>
    <label htmlFor="full-name">Full professional name</label><input id="full-name" required minLength={2} maxLength={120} value={name} onChange={e=>setName(e.target.value)} placeholder="Dr. Full Name"/>
    <label htmlFor="registration">Medical registration number</label><input id="registration" required minLength={2} maxLength={100} value={registration} onChange={e=>setRegistration(e.target.value)}/>
    <label htmlFor="authority">Licensing authority / medical council</label><input id="authority" required minLength={2} maxLength={120} value={authority} onChange={e=>setAuthority(e.target.value)}/>
    <label htmlFor="organization">Hospital or clinic</label><input id="organization" required minLength={2} maxLength={160} value={organization} onChange={e=>setOrganization(e.target.value)}/>
    <Notice message={error}/><button className="primary-button login-submit" disabled={busy}>{busy?'Submitting…':reapplying?'Resubmit for approval':'Submit for approval'}<ArrowRight size={17}/></button>
    {reapplying&&<button type="button" className="secondary-button" disabled={busy} onClick={()=>{setReapplying(false);setError('')}}><ArrowLeft size={16}/> Back to status</button>}</form></div></PortalFrame>
  const d=details[access.role]??details.disabled
  return <PortalFrame onExit={onExit}><div className="portal-card status-card">
    <div className={'state-icon '+(access.role==='pending'?'pending-icon':access.role==='rejected'?'failure':'')}>{access.role==='pending'?<Clock3 size={30}/>:access.role==='rejected'?<CircleAlert size={30}/>:<ShieldCheck size={30}/>}</div>
    <h1>{d.title}</h1><p>{d.description}</p>
    {app&&<div className="application-summary"><strong>{app.full_name}</strong><span>Attempt {app.attempt??1} · Submitted {formatDate(app.submitted_at)}</span>{access.role==='rejected'&&<div className="rejection-note"><strong>Rejection reason</strong><p>{app.review_note||'No review note recorded.'}</p></div>}</div>}
    <ApplicationHistory history={app?.history}/>
    {canReapply&&<button className="primary-button" onClick={startReapply}><UserPlus size={17}/> Reapply for approval</button>}
    <button className={canReapply?'secondary-button':'primary-button'} onClick={onRefresh}><RefreshCw size={17}/> Check status</button><button className="secondary-button" onClick={onExit}>Sign out</button>
  </div></PortalFrame>
}

const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
function ReviewCard({app,onReview,busy}:{app:Application;onReview:(app:Application,decision:'approve'|'reject',verified:boolean,note:string)=>void;busy:boolean}){
  const [verified,setVerified]=useState(false),[note,setNote]=useState('')
  return <article className="panel review-card"><div className="review-heading"><div><h3>{app.full_name}</h3><p>{app.email}</p><small className="attempt-label">{app.attempt>1?'Resubmitted · Attempt '+app.attempt:'Attempt 1'}</small></div><span className={'application-badge '+app.status}>{app.status}</span></div><dl className="review-details"><div><dt>Registration number</dt><dd>{app.registration_number}</dd></div><div><dt>Licensing authority</dt><dd>{app.licensing_authority}</dd></div><div><dt>Organization</dt><dd>{app.organization}</dd></div><div><dt>Submitted</dt><dd>{formatDate(app.submitted_at)}</dd></div></dl><ApplicationHistory history={app.history} showCredentials/>{app.status==='pending'?<div className="review-actions"><label className="check-label"><input type="checkbox" checked={verified} onChange={e=>setVerified(e.target.checked)}/> I independently verified the professional registration and identity.</label><label className="form-label">Review note (required for rejection)<textarea value={note} onChange={e=>setNote(e.target.value)} maxLength={400} placeholder="Do not enter patient information."/></label><div className="review-buttons"><button className="primary-button" disabled={busy||!verified} onClick={()=>onReview(app,'approve',verified,note)}>Approve clinician</button><button className="secondary-button danger" disabled={busy||!note.trim()} onClick={()=>onReview(app,'reject',false,note)}>Reject</button></div></div>:<p className="review-note">{app.review_note||'Review completed.'}</p>}</article>
}

export function Administrator({onExit,onRefreshAccess}:{onExit:()=>void;onRefreshAccess:()=>void}) {
  const [data,setData]=useState<AdminData|null>(null),[busy,setBusy]=useState(false),[error,setError]=useState(''),[success,setSuccess]=useState(''),[version,refresh]=useState(0)
  const [tab,setTab]=useState<'applications'|'assignments'>('applications'),[filter,setFilter]=useState('pending')
  const [doctor,setDoctor]=useState(''),[patient,setPatient]=useState(''),[consent,setConsent]=useState(''),[authorized,setAuthorized]=useState(false)
  const [decision,setDecision]=useState<{app:Application;decision:'approve'|'reject';verified:boolean;note:string}|null>(null)
  const [revoke,setRevoke]=useState<{clinician_id:string;patient_id:string}|null>(null)
  useEffect(()=>{let active=true;setData(null);setError('');getAdminData().then(d=>{if(active)setData(d)}).catch(e=>{if(active)setError(errorText(e))});return()=>{active=false}},[version])
  async function perform(action:()=>Promise<unknown>,message:string){setBusy(true);setError('');setSuccess('');try{await action();setSuccess(message);refresh(v=>v+1)}catch(e){setError(errorText(e))}finally{setBusy(false);setDecision(null);setRevoke(null)}}
  async function assign(e:FormEvent){e.preventDefault();if(!authorized||!uuid.test(patient.trim())||!doctor||consent.trim().length<3){setError('Provide a valid patient UID and confirm recorded authorization.');return}await perform(async()=>{await manageAssignment(doctor,patient.trim(),'assign',consent.trim());setPatient('');setConsent('');setAuthorized(false)},'Patient assignment saved.')}
  return <PortalFrame onExit={onExit} wide><div className="page-header"><div><h1>Administration</h1><p>Review professional credentials and manage authorized patient access.</p></div><button className="secondary-button" disabled={busy} onClick={()=>{setSuccess('');onRefreshAccess();refresh(v=>v+1)}}><RefreshCw size={16}/> Refresh</button></div>
    <div className="admin-tabs"><button className={tab==='applications'?'active':''} onClick={()=>setTab('applications')}>Clinician applications {data&&<span>{data.applications.filter(a=>a.status==='pending').length}</span>}</button><button className={tab==='assignments'?'active':''} onClick={()=>setTab('assignments')}>Patient assignments</button></div>
    <Notice message={error}/><Notice message={success} success/>
    {!data ? <div className="panel admin-empty">{error?'Could not load administrator workspace.':'Loading administrator workspace…'}</div>:tab==='applications'?<><div className="admin-filter"><h2>Applications</h2><select aria-label="Application status" value={filter} onChange={e=>setFilter(e.target.value)}><option value="pending">Pending review</option><option value="approved">Approved</option><option value="rejected">Rejected</option><option value="all">All applications</option></select></div><div className="reviews-grid">{data.applications.filter(a=>filter==='all'||a.status===filter).map(app=><ReviewCard key={app.id+':'+app.attempt} app={app} busy={busy} onReview={(app,decision,verified,note)=>setDecision({app,decision,verified,note})}/>)}</div>{!data.applications.some(a=>filter==='all'||a.status===filter)&&<div className="panel admin-empty"><CheckCircle2 size={27}/><b>No {filter==='all'?'':filter+' '}applications</b></div>}</>:<div className="assignment-grid"><section className="panel admin-form"><h2>Assign a patient</h2><p>Obtain and document the patient's authorization outside the app before assigning.</p><form onSubmit={assign}><label htmlFor="doctor">Approved clinician</label><select id="doctor" required value={doctor} onChange={e=>setDoctor(e.target.value)}><option value="">Select clinician</option>{data.clinicians.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select><label htmlFor="patient-uid">Patient Auth User UID</label><input id="patient-uid" required value={patient} onChange={e=>setPatient(e.target.value)} placeholder="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"/><label htmlFor="consent">Authorization reference</label><input id="consent" required minLength={3} maxLength={160} value={consent} onChange={e=>setConsent(e.target.value)} placeholder="Consent record ID (no medical information)"/><label className="check-label"><input type="checkbox" checked={authorized} onChange={e=>setAuthorized(e.target.checked)}/> I have verified the patient's identity and documented consent or lawful authorization.</label><button className="primary-button" disabled={busy||!authorized}>Assign patient</button></form></section><section className="panel admin-form"><h2>Active assignments</h2><p>Only authorization identifiers are visible here, not clinical records.</p>{!data.assignments.length?<div className="admin-empty">No active assignments.</div>:<div className="assign-list">{data.assignments.map(a=><article key={a.clinician_id+a.patient_id}><strong>{data.clinicians.find(c=>c.id===a.clinician_id)?.name||'Inactive clinician'}</strong><span>Patient UID: <code>{a.patient_id}</code></span><span>Assigned {formatDate(a.assigned_at)}</span><button className="secondary-button danger" disabled={busy} onClick={()=>setRevoke(a)}>Revoke access</button></article>)}</div>}</section></div>}
    {(decision||revoke)&&<div className="drawer-backdrop" role="presentation"><div className="confirm-modal" role="dialog" aria-modal="true" aria-label="Confirm authorization change"><h2>{decision?(decision.decision==='approve'?'Confirm approval':'Confirm rejection'):'Revoke patient access?'}</h2><p>{decision?decision.decision==='approve'?'Approve '+decision.app.full_name+' (attempt '+decision.app.attempt+') as a verified clinician? No patients will be assigned automatically.':'Reject '+decision.app.full_name+'’s application (attempt '+decision.app.attempt+')?':'The clinician will no longer have access to this patient on the next request.'}</p><div className="review-buttons"><button disabled={busy} className="secondary-button" onClick={()=>{setDecision(null);setRevoke(null)}}>Cancel</button><button disabled={busy} className="primary-button" onClick={()=>decision?perform(()=>reviewApplication(decision.app.id,decision.decision,decision.verified,decision.note,decision.app.attempt),'Application reviewed.'):revoke&&perform(()=>manageAssignment(revoke.clinician_id,revoke.patient_id,'revoke',''),'Assignment revoked.')}>{busy?'Saving…':'Confirm'}</button></div></div></div>}
  </PortalFrame>
}
