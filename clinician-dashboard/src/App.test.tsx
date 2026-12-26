// @vitest-environment happy-dom
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import App from './App'
import { demoSnapshot } from './demo'

const mock = vi.hoisted(() => ({ snapshot: vi.fn(), signIn: vi.fn(), signOut: vi.fn(), access: vi.fn(), submit: vi.fn(), admin: vi.fn(), review: vi.fn(), assign: vi.fn(), signUp: vi.fn(), reset: vi.fn(), update: vi.fn(), authCallback: null as null|((event:string,session:unknown)=>void) }))
vi.mock('./backend', () => ({
  getSnapshot: mock.snapshot, getPortalAccess:mock.access, submitApplication:mock.submit, getAdminData:mock.admin, reviewApplication:mock.review, manageAssignment:mock.assign,
  supabase: { auth: {
    onAuthStateChange: (callback: (event:string,session:unknown)=>void) => {mock.authCallback=callback;return { data: { subscription: { unsubscribe: () => {} } } }},
    signUp:mock.signUp, resetPasswordForEmail:mock.reset, updateUser:mock.update,
    signInWithPassword: mock.signIn,
    signOut: mock.signOut,
  } }
}))
const fake = demoSnapshot()
const fakeSession = { user: { id: fake.clinician.id } }
describe('clinician dashboard interactions', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mock.snapshot.mockResolvedValue(fake)
    mock.access.mockResolvedValue({role:'clinician'})
    mock.signUp.mockResolvedValue({data:{session:null},error:null})
    mock.reset.mockResolvedValue({data:{},error:null})
    mock.update.mockResolvedValue({data:{},error:null})
    mock.submit.mockResolvedValue({role:'pending'})
    mock.review.mockResolvedValue(undefined)
    mock.assign.mockResolvedValue(undefined)
    mock.signIn.mockResolvedValue({ data: { session: fakeSession }, error: null })
    mock.signOut.mockResolvedValue({ error: null })
  })
  afterEach(cleanup)
  it('demo is opt-in, interactive, and never requests live data', async () => {
    const user = userEvent.setup()
    render(<App />)
    expect(screen.getByRole('heading', { name: 'Welcome back' })).toBeTruthy()
    await user.click(screen.getByRole('button', { name: 'Explore demo dashboard' }))
    expect(screen.getByRole('heading', { name: 'Clinical overview' })).toBeTruthy()
    expect(screen.getByText(/Demo mode — fictional data/)).toBeTruthy()
    await user.click(screen.getByRole('button', { name: '7 days' }))
    expect(screen.getByRole('button', { name: '7 days' }).getAttribute('aria-pressed')).toBe('true')
    await user.click(screen.getByRole('button', { name: 'View all' }))
    await user.type(screen.getByRole('textbox', { name: 'Search by patient name' }), 'Meera')
    expect(screen.getAllByRole('row')).toHaveLength(2)
    await user.click(screen.getByRole('button', { name: 'View details for Meera Sample' }))
    expect(screen.getByRole('dialog')).toBeTruthy()
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(screen.queryByRole('dialog')).toBeNull()
    await user.click(screen.getByRole('button', { name: 'Training activity' }))
    await user.selectOptions(screen.getByRole('combobox', { name: 'Filter skill domain' }), 'attention')
    expect(screen.getByRole('heading', { name: 'Session history' })).toBeTruthy()
    expect(mock.snapshot).not.toHaveBeenCalled()
    expect(mock.signIn).not.toHaveBeenCalled()
    await user.click(screen.getAllByRole('button', { name: 'Exit demo' })[0])
    expect(screen.getByRole('heading', { name: 'Welcome back' })).toBeTruthy()
  })
  async function login() {
    const user = userEvent.setup()
    render(<App />)
    await user.type(screen.getByRole('textbox', { name: 'Email address' }), 'synthetic@example.com')
    await user.type(screen.getByLabelText('Password', { exact: true }), 'synthetic-password')
    await user.click(screen.getByRole('button', { name: 'Sign in' }))
    return user
  }
  it('does not expose dashboard content when clinician authorization fails', async () => {
    mock.snapshot.mockRejectedValue(new Error('Clinician access required'))
    await login()
    expect(await screen.findByRole('heading', { name: 'Dashboard unavailable' })).toBeTruthy()
    expect(screen.queryByRole('heading', { name: 'Clinical overview' })).toBeNull()
    expect(screen.queryByText('Meera Sample')).toBeNull()
  })
  it('loads verified clinician data and clears it on refresh if access is revoked', async () => {
    const user = await login()
    expect(await screen.findByRole('heading', { name: 'Clinical overview' })).toBeTruthy()
    expect(screen.queryByText(/Demo mode — fictional data/)).toBeNull()
    mock.snapshot.mockRejectedValue(new Error('Clinician access revoked'))
    await user.click(screen.getByRole('button', { name: 'Refresh dashboard' }))
    await waitFor(() => expect(screen.getByRole('heading', { name: 'Dashboard unavailable' })).toBeTruthy())
    expect(screen.queryByText('Meera Sample')).toBeNull()
  })
  it('registers an email account without granting clinical access and exposes password recovery', async () => {
    const user=userEvent.setup();render(<App/>)
    await user.click(screen.getByRole('button',{name:'Register as a doctor'}))
    await user.type(screen.getByLabelText('Email address'),'doctor@example.test')
    await user.type(screen.getByLabelText('Password (at least 12 characters)'),'synthetic-pass-123')
    await user.type(screen.getByLabelText('Confirm password'),'synthetic-pass-123')
    await user.click(screen.getByRole('button',{name:'Register and verify email'}))
    expect(await screen.findByRole('heading',{name:'Check your email'})).toBeTruthy()
    expect(mock.signUp).toHaveBeenCalledWith(expect.objectContaining({email:'doctor@example.test',options:expect.objectContaining({emailRedirectTo:expect.any(String)})}))
    expect(mock.snapshot).not.toHaveBeenCalled()
    await user.click(screen.getByRole('button',{name:'Back to sign in'}))
    await user.click(screen.getByRole('button',{name:'Forgot password?'}))
    await user.type(screen.getByLabelText('Email address'),'doctor@example.test')
    await user.click(screen.getByRole('button',{name:'Send reset link'}))
    expect(await screen.findByRole('heading',{name:'Check your email'})).toBeTruthy()
    expect(mock.reset).toHaveBeenCalled()
  })
  it('submits professional details, shows pending approval, and loads dashboard only after approval',async()=>{
    mock.access.mockResolvedValue({role:'apply'})
    const user=await login()
    expect(await screen.findByRole('heading',{name:'Professional application'})).toBeTruthy()
    await user.type(screen.getByLabelText('Full professional name'),'Dr Synthetic')
    await user.type(screen.getByLabelText('Medical registration number'),'REG-123')
    await user.type(screen.getByLabelText('Licensing authority / medical council'),'Synthetic Council')
    await user.type(screen.getByLabelText('Hospital or clinic'),'Synthetic Clinic')
    mock.access.mockResolvedValue({role:'pending',application:{full_name:'Dr Synthetic',submitted_at:new Date().toISOString()}})
    await user.click(screen.getByRole('button',{name:'Submit for approval'}))
    expect(await screen.findByRole('heading',{name:'Application under review'})).toBeTruthy()
    expect(mock.submit).toHaveBeenCalledWith({name:'Dr Synthetic',registration:'REG-123',authority:'Synthetic Council',organization:'Synthetic Clinic'})
    expect(mock.snapshot).not.toHaveBeenCalled()
    mock.access.mockResolvedValue({role:'clinician'})
    await user.click(screen.getByRole('button',{name:'Check status'}))
    expect(await screen.findByRole('heading',{name:'Clinical overview'})).toBeTruthy()
  })
  it('routes patient accounts away from the onboarding flow and clinical data',async()=>{
    mock.access.mockResolvedValue({role:'patient'})
    await login()
    expect(await screen.findByRole('heading',{name:'Patient account detected'})).toBeTruthy()
    expect(mock.snapshot).not.toHaveBeenCalled()
    expect(mock.admin).not.toHaveBeenCalled()
  })
  it('requires credentials verification and confirmation to approve an application',async()=>{
    mock.access.mockResolvedValue({role:'admin'})
    const id='00000000-0000-0000-0000-000000000021'
    const applicant={id,full_name:'Dr Synthetic',email:'doctor@example.test',registration_number:'REG-123',licensing_authority:'Test Council',organization:'Test Clinic',status:'pending',submitted_at:new Date().toISOString(),reviewed_at:null,review_note:null}
    mock.admin.mockResolvedValue({applications:[applicant],clinicians:[],assignments:[]})
    const user=await login()
    expect(await screen.findByRole('heading',{name:'Administration'})).toBeTruthy()
    const approve=await screen.findByRole('button',{name:'Approve clinician'})
    expect((approve as HTMLButtonElement).disabled).toBe(true)
    await user.click(screen.getByLabelText(/I independently verified/))
    await user.click(approve)
    expect(screen.getByRole('dialog')).toBeTruthy()
    expect(mock.review).not.toHaveBeenCalled()
    mock.admin.mockResolvedValue({applications:[{...applicant,status:'approved'}],clinicians:[{id,name:'Dr Synthetic'}],assignments:[]})
    await user.click(screen.getByRole('button',{name:'Confirm'}))
    await waitFor(()=>expect(mock.review).toHaveBeenCalledWith(id,'approve',true,''))
    expect(mock.snapshot).not.toHaveBeenCalled()
    await user.click(screen.getByRole('button',{name:'Patient assignments'}))
    const patient='00000000-0000-0000-0000-000000000011'
    await user.selectOptions(await screen.findByLabelText('Approved clinician'),id)
    await user.type(screen.getByLabelText('Patient Auth User UID'),patient)
    await user.type(screen.getByLabelText('Authorization reference'),'consent-123')
    const assign=screen.getByRole('button',{name:'Assign patient'})
    expect((assign as HTMLButtonElement).disabled).toBe(true)
    await user.click(screen.getByLabelText(/I have verified the patient's identity/))
    await user.click(assign)
    await waitFor(()=>expect(mock.assign).toHaveBeenCalledWith(id,patient,'assign','consent-123'))
  })
  it('recovers passwords without requesting clinician data',async()=>{
    const {act}=await import('@testing-library/react')
    const user=userEvent.setup();render(<App/>)
    act(()=>mock.authCallback?.('PASSWORD_RECOVERY',fakeSession))
    expect(await screen.findByRole('heading',{name:'Choose a new password'})).toBeTruthy()
    await user.type(screen.getByLabelText('Password (at least 12 characters)'),'synthetic-new-123')
    await user.type(screen.getByLabelText('Confirm password'),'synthetic-new-123')
    await user.click(screen.getByRole('button',{name:'Update password'}))
    expect(await screen.findByRole('heading',{name:'Password updated'})).toBeTruthy()
    expect(mock.update).toHaveBeenCalledWith({password:'synthetic-new-123'})
    expect(mock.snapshot).not.toHaveBeenCalled()
    expect(mock.access).not.toHaveBeenCalled()
  })

})
