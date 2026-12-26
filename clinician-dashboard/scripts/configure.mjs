// Replicate the client-side Supabase configuration already used by Flutter.
// No private keys, service-role keys, or live database calls are involved.
import { readFileSync, writeFileSync, existsSync } from 'node:fs'
const config = new URL('../../lib/core/supabase_config.dart', import.meta.url)
const target = new URL('../.env.local', import.meta.url)
if (existsSync(target)) {
  console.log('Existing .env.local preserved. Edit it to change projects.')
  process.exit(0)
}
const dart = readFileSync(config, 'utf8')
const url = dart.match(/supabaseUrl\s*=\s*'([^']+)'/)?.[1]
const key = dart.match(/supabaseAnonKey\s*=\s*'([^']+)'/)?.[1]
if (!url?.startsWith('https://') || !key?.startsWith('sb_publishable_')) {
  console.error('No valid Supabase publishable key found. Copy .env.example to .env.local and configure it manually.')
  process.exit(1)
}
writeFileSync(target, 'VITE_SUPABASE_URL=' + url + '\nVITE_SUPABASE_PUBLISHABLE_KEY=' + key + '\n', { mode: 0o600 })
console.log('Configured clinician dashboard with the existing Flutter Supabase project.')
