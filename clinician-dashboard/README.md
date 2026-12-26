# CogniTrain clinician portal

React + TypeScript + Vite dashboard for reviewing assigned patients and completed cognitive training exercises. It connects to the existing Cognitrain Supabase project; the Flutter application and its recording RPC are unchanged.

## Run locally

Requires Node.js 20.19+ or 22.12+.

From the Cogni repository root:

```bash
cd clinician-dashboard
npm ci
npm run configure
npm run dev
```

Open the localhost URL printed by Vite (normally http://127.0.0.1:5173). The configure script uses the existing Flutter app's project URL and **publishable** key, verified against the Supabase project. It preserves any existing ignored `.env.local`. Never use a service-role key or database password in browser configuration.

Choose **Explore demo dashboard** for entirely fictional, offline sample records. Real data requires an authorized clinician account.

## Live database integration (deployed)

The migration `../supabase/migrations/20261226060630_clinician_portal_existing_schema.sql` was applied on 26 December 2026. It is already deployed to the existing Cognitrain project; **do not run it again there**.

Existing authoritative tables are reused:

| Table | Use |
| --- | --- |
| `profiles` | Patient profile |
| `game_sessions` | Completed exercise activity; source of dashboard metrics |
| `game_performance` | Existing aggregate performance |
| `game_types` | Game catalog; added nullable `skill_domain` |
| `adaptive_levels` | Existing adaptive difficulty |
| `doctor_patients` | Authorized assignments; added `revoked_at` |

The original `public.record_game_session()` routine is preserved. The project owner confirmed `accuracy` uses a 0–100 percentage. No transformation is applied beyond validation. Missing/invalid scores appear as — and are excluded from the mean; completed sessions still count. The existing Memory Match, Pattern Recall and Sequence Memory catalog entries are classified as memory exercises. Unmapped games appear as Unclassified until an administrator classifies them in `game_types.skill_domain`.

The migration creates an administrator-only clinician roster in `cogni_clinician_private.clinicians`. It removes the prior self-assignment policy and reduces table grants to operations used by the existing app; patients retain their own profile and exercise read/write operations. Existing clinician-specific RLS policies now require active clinician status and a non-revoked assignment. The public invoker RPC `cogni_clinician_snapshot()` calls a checked, fixed-search-path private function and returns limited profile fields and 90 days of completed training sessions **only** for assigned patients. It does not return medication, sleep, mood, or other contextual fields.

## Onboarding and approvals (v0.3)

The second live migration, `../supabase/migrations/20261226065424_clinician_registration_review.sql`, was also deployed on 26 December 2026. Do not re-run deployed migrations on the same project. The original Flutter app and patient data are unchanged.

### One-time email setup (Supabase Dashboard)

1. In Authentication → Providers → Email, ensure email signups and **Confirm email** are enabled. These configuration settings are shared with your Flutter app; its signup screen already handles email confirmation.
2. In Authentication → URL Configuration, keep the existing Site URL and add these exact additional Redirect URLs for the local clinician dashboard:
   - `http://localhost:5173/`
   - `http://127.0.0.1:5173/`
   For a later deployed portal use its exact HTTPS origin and path as well.
3. Supabase's built-in mail sender is restricted to project-team email addresses and rate-limited; configure a custom SMTP service for onboarding external doctors. See [Supabase SMTP configuration](https://supabase.com/docs/guides/auth/auth-smtp) and [redirect URL documentation](https://supabase.com/docs/guides/auth/redirect-urls). Never put SMTP secrets in the frontend. Test delivery and recovery links before using real accounts.

### Doctor registration

1. On the login screen select **Register as a doctor**. Enter a professional email and a password of at least 12 characters.
2. Open the signup confirmation link. Sign in if prompted. The server checks the authenticated user's Auth confirmation record (including confirmation email send time); auto-confirmed signups without a confirmation email are not eligible.
3. Enter full professional name, medical registration number, licensing authority/medical council and hospital/clinic. Submit for review.
4. The applicant sees **Application under review**. The app does not request patient data for applicants. Rejected applications show the review outcome. A rejected applicant may choose **Reapply for approval**, correct the prefilled professional details, and explicitly resubmit from the same confirmed Auth account. The earlier decision is retained in the history. No second signup or automatic approval occurs.
5. After approval click **Check status**, or sign in again. The approved clinician sees an empty patient list until an administrator separately authorizes patient assignments.
6. **Forgot password?** requests a reset email. Open it in the browser and choose a new password, then sign in again.

### Bootstrap the first administrator (trusted administrator only)

There is deliberately no public registration for administrators. In Supabase Dashboard → Authentication → Users, create a separate administrator Auth account with an email you control and confirm it as appropriate. Never reuse the patient account or a clinician account. Copy the administrator's **User UID** (not their password). To enable it with the trusted SQL Editor, replace both placeholders in the query:

```sql
insert into cogni_clinician_private.portal_admins (user_id, display_name)
select u.id, 'Administrator display name'
from auth.users u
where u.id = 'ADMIN_AUTH_USER_UUID'::uuid
  and u.email_confirmed_at is not null
  and u.is_anonymous is not true
  and not exists (select 1 from public.profiles p where p.id=u.id)
  and not exists (select 1 from cogni_clinician_private.clinicians c where c.user_id=u.id)
  and not exists (select 1 from cogni_clinician_private.applications a where a.user_id=u.id);
```

Check that exactly one row was inserted; zero rows means the account is ineligible or the UID is wrong. No administrator has been bootstrapped automatically. Sign in to the same dashboard using this newly enrolled administrator account. The app routes it to **Administration**, not the clinical workspace.

### Administrator review and assignment

- Review the professional application; independently verify the applicant's identity and registration with the responsible licensing authority. Check the verification attestation and confirm **Approve clinician**, or reject with a reason. This is a manual review, not automated medical-license verification.
- Under **Patient assignments**, choose an approved clinician and enter the exact existing patient Auth User UID, obtained through a trusted authorized workflow. Verify patient identity and obtain and document consent or another lawful authorization first. Enter an authorization record reference (do not enter medical information). Verify the authorization checkbox and select **Assign patient**.
- Revoke an assignment from the active assignments list. Data access is removed from the backend immediately; the clinician refreshes or signs in again to clear the previous client snapshot.
- Applications, administrator roster and the review/assignment audit are private RLS-enabled tables with no direct client table access. All role changes and assignment writes require checked administrator RPCs. The admin portal exposes application data and assignment IDs, not clinical performance or patient lists. A professional registration number is applicant-provided until a human verifies it. The audit records who approved/rejected/assigned/revoked, time and consent reference for assignment.

To disable an administrator, a trusted database owner can set `is_active = false` in `cogni_clinician_private.portal_admins`. Disable a clinician via `cogni_clinician_private.clinicians.is_active`. Do not allow clients to write either roster. Admin/clinician accounts should use MFA in a clinical production deployment; deployment, SMTP and MFA enforcement are not configured by these migrations.

## Reapplication after rejection

The migration `../supabase/migrations/20261226085532_clinician_reapplication.sql` is deployed to the existing Cognitrain project. It adds an attempt counter to the current application row and a private, RLS-protected rejection archive. Existing applications retain their current status and begin at attempt 1.

- A rejected doctor signs in using the same verified email/password, reads the rejection reason, and clicks **Reapply for approval**. The form is prefilled with previously submitted details; the doctor edits and explicitly resubmits. Status becomes pending only after a successful server write.
- Admins see the new attempt in Pending review, labeled **Resubmitted · Attempt N**. Expand **Previous applications** to see prior credentials, rejection notes and review dates. Independently verify the latest credentials before approving.
- A resubmit atomically archives the previous rejected submission, including its review time, reviewer ID and reason, rather than deleting the previous decision. The archive is not writable or readable directly by clients. The applicant sees only their own history; the administrator RPC returns review history for the applicant queue.
- Only a confirmed account with a rejected application can resubmit. Pending submissions cannot be duplicated; patients, clinicians and administrators cannot use the applicant RPC. Approval remains a separate administrator operation. Review requests include the exact attempt number; older dashboards can only review attempt 1 to prevent stale approval.
- Approval still grants no patient access until a separate authorized assignment. No Auth user, password, role, patient profile or exercise result is changed by updating the app.

## Dashboard behavior

- Overview: assigned caseload, patients trained, mean exercise accuracy, daily and domain activity, and follow-up queue.
- Patients: search, status filtering, sort and individual details.
- Training activity: completed session history and filters; refresh to read the current hosted backend data.
- Reporting period: 7, 30 or 90 calendar days. Accuracy is the mean of valid completed-session percentages.
- Follow-up: engagement reminder when neither assignment nor a recorded session occurred in the past seven days, not a cognitive decline or medical diagnosis.
- Credentials and fetched patient data remain in memory, not browser local storage.

## Verification

```bash
npm run build
npm test
npx playwright install chromium
npm run test:e2e
```

The PostgreSQL test suite models the inspected live schema and existing recording routine. In addition, a rollback-only hosted database verification exercised clinician authorization, assignment scoping, percentage mapping, revocation, and rejection of unauthorized callers. All synthetic rows were reverted: the original Auth user, profile, 6 sessions, 3 game catalog entries and zero assignments remained. The onboarding test suite includes email confirmation and auto-confirm guards, applicant isolation, rejection, reapplication, archival of previous attempts, stale review protection, review checks, assignment authorization, and audit entries. Rollback-only hosted verification passed without leaving synthetic accounts or records. Browser tests use demo or simulated Auth records; real email delivery, password recovery links and live administrator/clinician login still require the configuration and accounts described above.

## Production considerations

This is a research/portfolio MVP, not a validated clinical decision support system. Before real-world patient use, establish consent, access auditing, session timeouts, retention/deletion, HTTPS deployment, workflow and clinical validation, and independent security and usability tests. Remaining Supabase advisories identify duplicate RLS policies, per-row Auth checks, disabled leaked-password protection and RLS-enabled private tables without direct policies (intentional deny-by-default access). Review performance advisories and enable password leak protection where available. Before production, enforce administrator MFA, configure reliable SMTP and anti-abuse controls, implement operational access review and data retention, and independently validate the clinical workflow.
