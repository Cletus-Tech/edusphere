# Lenora product and migration audit

**Audit branch:** `rebrand/lenora-implementation`
**Base branch:** `rebrand/lenora-foundation`
**Scope:** tracked Flutter source, platform metadata, assets, workflows, tests, and checked-in documentation.

This is a source audit, not an end-to-end acceptance report. The environment
does not contain Flutter or Dart, and outbound requests to the configured
Supabase project failed before an HTTP response. As a result, source
implementations below are not described as production-verified. No database
or storage mutations were made.

## 1. Existing implementation in source

The following modules have substantive UI and repository/service code. They
still need runtime and backend verification:

| Area | Evidence in this repository | Verification state |
|---|---|---|
| Authentication | Supabase email registration/sign-in, password reset, Google OAuth in `lib/services/firebase/auth_service.dart` | Not exercised against Supabase |
| User and roles | `UserModel`, `UserRepository`, personal-information editor, admin entry points and user-management screens | Profile edit is implemented in source; RLS and role rows not inspected |
| Academic discovery | Institution, faculty, department, course, university, JAMB, WAEC and NECO screens/repositories | Not exercised against live records |
| Learning materials | Student library/details, admin editor, upload history and material repository | Storage and live records not verified |
| Examinations | Exam/question/session/attempt repositories, runner, scoring, results, history and admin screens | Not exercised end-to-end |
| Community | Feed, post creation, comments/reactions/bookmarks repositories | Not exercised against live records |
| Admin | User, academic structure, learning material, CBT, app settings, feature flags, banners and audit screens | Server-side authorization not verified |
| Appearance | Light/dark/system theme preference and shared themes | Widget/runtime verification unavailable |
| Notifications | Supabase notification repository plus optional Firebase Messaging transport | Provider configuration and delivery not verified |

## 2. Partial functionality and known defects

- The Supabase client is initialized in `lib/main.dart`, and application
  repositories use Supabase. There are no checked-in SQL migrations, schema
  snapshot, or storage policy definitions, so database compatibility, indexes,
  triggers, RLS, and bucket policies cannot be audited or reproduced here.
- `StorageService` maps legacy paths to `profile-avatars`, `academic-resources`,
  `community-media`, `submissions`, `marketplace-listing-images`,
  `billboard-media`, and the legacy `creatorverse-media` bucket. This is a
  code mapping only; live bucket existence and access policies were not
  verified. Academic and submission objects are private in the client code,
  but their generated signed URLs currently last one year.
- Upload callbacks report request start and completion; the Supabase SDK path
  used here does not expose byte-level progress. Retry is in-memory and does
  not survive an app restart.
- Profile provides theme selection, personal details and avatar editing,
  academic-profile navigation, About Lenora, and a role-gated admin entry.
  Personal profile updates are implemented in source but not backend-verified.
  Saved downloads, notes, certificate browsing/verification,
  notification/privacy preferences, account settings, and support requests
  do not have completed user flows.
- Academic profile UI exists, but its full dependent-dropdown persistence and
  behavior have not been verified against the live academic tables.
- The exam engine has substantial code, but the available project does not
  demonstrate bulk-import correctness, configured non-MCQ scoring, concurrent
  exam behavior, or server-enforced attempt integrity.
- Admin reports/analytics, certificate management, upload-management audit
  views, and a verifiable admin audit/RLS boundary are incomplete or
  unverified.

## 3. Dead, placeholder, or unimplemented destinations

- The main route table is `/`, `/onboarding`, `/login`, `/register`,
  `/forgot-password`, `/home`, `/jamb`, `/waec`, `/neco`, `/cbt`, and
  `/university`.
- The home shell has Home, Learn, Community, AI Tutor, and Profile tabs.
- AI Tutor, Study Plan, and Performance Analytics still render
  `FeaturePlaceholder` screens. They are not complete features.
- The profile's former empty My Downloads, My Notes, My Certificates, and
  Help & Support rows were removed from navigation rather than presenting
  false working actions. These remain implementation work.
- Classroom sessions, tutorial participation, assignments/submissions,
  certificate verification, and a working support-request route are not
  demonstrated by this source tree.

## 4. Firebase references and migration status

- `pubspec.yaml` contains Firebase Core and Messaging, but not Firebase Auth,
  Firestore, or Firebase Storage packages.
- Firebase is initialized only to support the optional messaging transport.
  Authentication and repository/storage calls in the application use
  Supabase despite legacy `services/firebase/` file paths and names.
- The Android Google Services configuration and platform Firebase options
  still refer to the old Firebase app. FCM is therefore not verified for a
  new Lenora application identity.
- `README.md` previously described Firebase Authentication/Firestore/Storage
  as the application backend; that documentation was stale and has been
  replaced.

## 5. Backend work requiring schema access

No migration files were found. Personal-name and avatar updates now use the
existing `profiles` columns referenced by `UserRepository`; this source change
does not add a schema migration. An additive migration
`supabase/migrations/20261228122449_lenora_personal_features.sql` now defines
personal notes, downloads, certificates and support requests with RLS policies.
It has not been applied or live-tested. The Supabase schema/policies still need
to be captured and reviewed before applying migrations or adding further
changes for academic
records, downloads, notes, certificates, support requests, assignments/
submissions, CBT administration, reports, and upload history. The app
currently references tables including `lenora_documents`,
`lenora_app_settings`, `lenora_feature_flags`, `lenora_banners`, and feature
tables; their definitions and policies are not present in this checkout.

The Supabase project was contacted read-only using the client publishable key
already configured in the app. Both schema and bucket inspection failed at
network resolution, so no live database or storage-policy claims are made.

## 6. Branding and platform identifiers

- The app title, Android display label, web title/manifest, theme palette,
  browser favicon, web icons, Android launcher/adaptive icons, iOS app icons
  and display name, and Linux/Windows window titles have Lenora branding in
  this branch.
- Android/iOS/Linux application identifiers still use
  `com.cletustech.edusphere`. They were not changed because the currently
  configured Firebase application is registered to that identifier and
  changing it can break upgrades, OAuth/FCM, and desktop local-data continuity.
  A new identifier and matching provider configuration require the owner's
  decision before those identity changes are safe.
- `edusphere_theme_mode` remains the persisted theme-preference key so
  existing users do not lose their saved appearance choice.
- `creatorverse-media` and creator-profile data paths remain only as legacy
  storage/data compatibility references; no storage object or historical
  record was deleted.

## 7. Checks and remaining release gates

- The code now uses byte-based file selection/upload for web-compatible
  storage paths and CSV imports. Focused `FileValidator` tests were added.
- Flutter/Dart commands, Android/web builds, and the 15 requested user
  journeys were not run because Flutter/Dart are not installed in this
  environment.
- Live RLS/storage verification and applying database migrations are blocked
  by unavailable Supabase network access. No production changes were made.
- The GitHub Pages workflow now includes the implementation branch. A preview
  URL is only available after a successful GitHub Actions deployment.
- `main` and `rebrand/lenora-foundation` have not been changed.
