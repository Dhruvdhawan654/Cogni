import { test, expect } from '@playwright/test'
test('demo dashboard supports patient search and drilldown without network access', async ({ page }) => {
  const externalRequests: string[] = []
  await page.route('**/*', route => {
    if (!route.request().url().startsWith('http://127.0.0.1:4177')) {
      externalRequests.push(route.request().url().split('?')[0])
      return route.abort()
    }
    return route.continue()
  })
  await page.goto('/')
  await expect(page.getByRole('heading', { name: 'Welcome back' })).toBeVisible()
  await page.getByRole('button', { name: 'Explore demo dashboard' }).click()
  await expect(page.getByRole('heading', { name: 'Clinical overview' })).toBeVisible()
  await expect(page.getByText('Demo mode — fictional data')).toBeVisible()
  await page.getByRole('button', { name: '7 days', exact: true }).click()
  await expect(page.getByRole('button', { name: '7 days', exact: true })).toHaveAttribute('aria-pressed', 'true')
  await page.getByRole('button', { name: 'View all' }).click()
  await page.getByRole('textbox', { name: 'Search by patient name' }).fill('Meera')
  await expect(page.getByRole('table').getByRole('row')).toHaveCount(2)
  await page.getByRole('button', { name: 'View details for Meera Sample' }).click()
  await expect(page.getByRole('dialog')).toBeVisible()
  await page.keyboard.press('Escape')
  await expect(page.getByRole('dialog')).toHaveCount(0)
  await page.getByRole('button', { name: 'Training activity', exact: true }).click()
  await page.getByRole('combobox', { name: 'Filter skill domain' }).selectOption('attention')
  await expect(page.getByRole('heading', { name: 'Session history' })).toBeVisible()
  expect(externalRequests).toEqual([])
  await page.getByRole('button', { name: 'Exit demo', exact: true }).first().click()
  await expect(page.getByRole('heading', { name: 'Welcome back' })).toBeVisible()
})
test('mobile dashboard has no page-wide horizontal overflow', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.goto('/')
  await page.getByRole('button', { name: 'Explore demo dashboard' }).click()
  await expect(page.getByRole('heading', { name: 'Clinical overview' })).toBeVisible()
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(390)
  await page.getByRole('button', { name: 'Open navigation' }).click()
  await page.getByRole('button', { name: 'Patients', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Assigned patients' }).first()).toBeVisible()
})

test('registration form and recovery link work with a simulated Auth service on mobile', async ({page})=>{
  const calls:string[]=[]
  await page.setViewportSize({width:390,height:844})
  await page.route('**/*',async route=>{
    const u=new URL(route.request().url())
    if(u.origin==='http://127.0.0.1:4177')return route.continue()
    if(u.pathname==='/auth/v1/signup'){
      calls.push('signup')
      return route.fulfill({json:{id:'00000000-0000-0000-0000-000000000099',aud:'authenticated',role:'authenticated',email:'synthetic@example.test',created_at:'2026-12-26T00:00:00Z',user_metadata:{},app_metadata:{},identities:[]}})
    }
    if(u.pathname==='/auth/v1/recover'){
      calls.push('recover')
      return route.fulfill({json:{}})
    }
    return route.abort()
  })
  await page.goto('/')
  await page.getByRole('button',{name:'Register as a doctor'}).click()
  await expect(page.getByRole('heading',{name:'Create clinician account'})).toBeVisible()
  expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(390)
  await page.getByLabel('Email address').fill('synthetic@example.test')
  await page.getByLabel('Password (at least 12 characters)').fill('synthetic-password-123')
  await page.getByLabel('Confirm password').fill('synthetic-password-123')
  await page.getByRole('button',{name:'Register and verify email'}).click()
  await expect(page.getByRole('heading',{name:'Check your email'})).toBeVisible()
  expect(calls).toEqual(['signup'])
  await page.getByRole('button',{name:'Back to sign in'}).click()
  await page.getByRole('button',{name:'Forgot password?'}).click()
  await page.getByLabel('Email address').fill('synthetic@example.test')
  await page.getByRole('button',{name:'Send reset link'}).click()
  await expect(page.getByRole('heading',{name:'Check your email'})).toBeVisible()
  expect(calls).toEqual(['signup','recover'])
})

test('rejected applicant resubmits corrected credentials with the same session on mobile',async({page})=>{
  const id='00000000-0000-0000-0000-000000000099',now=new Date().toISOString()
  const user={id,aud:'authenticated',role:'authenticated',email:'synthetic@example.test',created_at:now,user_metadata:{},app_metadata:{}}
  const token=Buffer.from(JSON.stringify({alg:'HS256',typ:'JWT'})).toString('base64url')+'.'+Buffer.from(JSON.stringify({sub:id,role:'authenticated',exp:Math.floor(Date.now()/1000)+3600})).toString('base64url')+'.synthetic'
  const original={attempt:1,full_name:'Test Doctor',registration_number:'TEST-OLD',licensing_authority:'Synthetic Council',organization:'Synthetic Clinic',submitted_at:now,reviewed_at:now,review_note:'Registration typo',history:[]}
  let status={role:'rejected',application:original}
  let payload:Record<string,unknown>|undefined
  const forbidden:string[]=[]
  await page.setViewportSize({width:390,height:844})
  await page.route('**/*',async route=>{
    const u=new URL(route.request().url())
    if(u.origin==='http://127.0.0.1:4177')return route.continue()
    if(u.pathname==='/auth/v1/token')return route.fulfill({json:{access_token:token,token_type:'bearer',expires_in:3600,refresh_token:'synthetic-refresh-token',user}})
    if(u.pathname.endsWith('/rpc/cogni_portal_status'))return route.fulfill({json:status})
    if(u.pathname.endsWith('/rpc/cogni_resubmit_application')){
      payload=route.request().postDataJSON() as Record<string,unknown>
      status={role:'pending',application:{...original,attempt:2,registration_number:String(payload.p_registration),review_note:null,reviewed_at:null,history:[{...original,archived_at:now}]}} as typeof status
      return route.fulfill({json:status})
    }
    forbidden.push(u.pathname)
    return route.abort()
  })
  await page.goto('/')
  await page.getByLabel('Email address').fill(user.email)
  await page.getByLabel('Password',{exact:true}).fill('synthetic-password-123')
  await page.getByRole('button',{name:'Sign in',exact:true}).click()
  await expect(page.getByRole('heading',{name:'Application not approved'})).toBeVisible()
  await expect(page.getByText('Registration typo')).toBeVisible()
  expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(390)
  await page.getByRole('button',{name:'Reapply for approval'}).click()
  await expect(page.getByRole('heading',{name:'Correct your application'})).toBeVisible()
  await expect(page.getByLabel('Medical registration number')).toHaveValue('TEST-OLD')
  await page.getByLabel('Medical registration number').fill('TEST-NEW')
  await page.getByRole('button',{name:'Resubmit for approval'}).click()
  await expect(page.getByRole('heading',{name:'Application under review'})).toBeVisible()
  expect(payload).toMatchObject({p_attempt:1,p_registration:'TEST-NEW'})
  await page.getByText('Previous applications (1)').click()
  await expect(page.getByText('Registration typo')).toBeVisible()
  expect(forbidden.filter(p=>p.includes('/rpc/'))).toEqual([])
})
