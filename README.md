# cogni_train

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Clinician web dashboard

The [clinician-dashboard/](clinician-dashboard/) directory contains the React + TypeScript clinician portal with doctor onboarding, administrator approval, and consent-based patient assignments. Both the Flutter app and dashboard use the same Supabase backend.

From the repository root, after cloning or pulling the project:

```sh
cd clinician-dashboard
npm ci
npm run configure
npm run dev
```

Open the localhost address printed by Vite. For future updates, run `git pull --ff-only` from your clean Git working tree; rerun `npm ci` only when `package.json` or `package-lock.json` changes (or on a fresh checkout). See the [clinician setup guide](clinician-dashboard/README.md) for email configuration, first administrator provisioning, live database integration, testing, and security considerations.

Versioned database changes are in [supabase/migrations/](supabase/migrations/). The documented migrations are already applied to the existing Cognitrain project; do not run them there a second time. Never commit secret keys, credentials, `.env.local`, or patient data.
