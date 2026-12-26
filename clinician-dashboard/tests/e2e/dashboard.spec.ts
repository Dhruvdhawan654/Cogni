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
