# Lenora — Phase 0 Repository Audit and Build Sequence

> **Historical snapshot.** The current implementation audit is
> [`LENORA_PRODUCT_AUDIT.md`](LENORA_PRODUCT_AUDIT.md). This document's
> earlier blue-brand direction, Firebase-primary description, and instruction
> to implement directly on `rebrand/lenora-foundation` have been superseded.
> Current work belongs on `rebrand/lenora-implementation`; the foundation
> branch and `main` remain unchanged.

**Repository:** Cletus-Tech/edusphere  
**Working branch:** rebrand/lenora-foundation  
**Backup branch:** backup/edusphere-before-lenora  
**Audit basis:** Current working-branch tree, README, architecture notes, selected stage changelogs and source files inspected before implementation.

## 1. Safety rules

- All Lenora work happens on `rebrand/lenora-foundation`.
- Keep `main` and `backup/edusphere-before-lenora` unchanged.
- Do not delete old code until the Lenora replacement is implemented and verified.
- Do not change the live Supabase project or existing Firebase resources as part of a UI-only stage.
- Do not claim a feature is complete based on a screen or changelog alone; verify its implementation and tests.
- Build one product only: Lenora. Vibora, Linkora and Shopora are not part of this implementation.

## 2. Verified repository baseline

The repository is a Flutter application with Android, iOS, Linux, Windows and Web platform folders. The inspected tree includes:

- `lib/features/splash`, `onboarding`, `auth`, `home`, `learn`, `profile`
- `lib/features/university`, `jamb`, `waec`, `neco`, `exam_prep`, `cbt`
- `lib/features/admin` with academic structure, CBT, exam preparation, learning materials, users, audit logs and settings
- `lib/models`, `repositories`, `services`, `shared` and `theme`
- `.github/workflows/build-apk.yml`

The current Flutter package is `edusphere`, app title is `EduSphere`, Android namespace/application ID are `com.cletustech.edusphere`, and the workflow builds an APK on pushes to `main` or manual dispatch. The workflow's artifact is named `edusphere-release-apk`.

## 3. Existing backend dependency

The inspected app bootstrap and repository architecture are Firebase-based:

- Firebase Core
- Firebase Authentication
- Cloud Firestore
- Firebase Storage
- Firebase Messaging
- Google Sign-In

The current app starts Firebase and its messaging, feature-flag, branding, dashboard-configuration and upload services. The existing architecture document describes Firestore repositories and Firebase security rules.

**Consequence:** Supabase migration is a separate foundational engineering task. It must not be mixed casually into the first visual rebrand commit. We need a complete inventory of Firebase call sites, existing live data and the Supabase schema before changing backend services. Never put Supabase service-role credentials in the app.

## 4. Existing functionality that must be evaluated before removal

The tree and changelogs show substantial existing implementation, including:

- Login, registration and password recovery
- Splash and onboarding
- Light/dark theme provider and shared UI components
- Student home shell and dashboard
- Learning library and learning-material administration
- Academic institution/course structures and bulk CSV import foundations
- JAMB, WAEC and NECO modules
- CBT question management, exam runner, sessions, scoring, result and history paths
- Admin controls, audit logs and user management
- AI tutor and community modules
- Creator profile features

This list is a discovery inventory, not a claim that every feature is fully complete or production-ready. The community and creator/social functionality must be assessed for removal or separation because general social networking belongs to Vibora, not Lenora. Academic discussion and classroom features may remain in Lenora when they are genuinely education-specific.

## 5. Immediate design direction

Lenora's visual system should follow the user's supplied references:

- Royal blue and white as the main identity.
- Deep navy for contrast and dark surfaces.
- Restrained purple accent and controlled gradients.
- Clean typography, consistent spacing and standard icons.
- Professional, uncluttered forms and cards.
- No decorative emoji icons, random icon styles or inconsistent visual treatments.
- Accessible touch targets, contrast and responsive layouts.
- The onboarding, login and registration experience should be designed as one coherent flow.

## 6. Ordered implementation gates

### Gate 0 — Baseline audit (this document)
Record current architecture, feature inventory, dependencies, safety constraints and build workflow before modifying code.

### Gate 1 — Brand and design foundation
- Establish Lenora name, tagline and design tokens.
- Update app metadata and visible product ownership labels.
- Establish consistent theme, typography, buttons, fields, cards and icon conventions.
- Ensure light and dark modes remain coherent.
- Review splash and onboarding against the supplied visual references.
- Do not change authentication or backend behaviour in this gate.

**Exit criteria:** app metadata and all shared visual foundations are consistent; static analysis and widget tests pass.

### Gate 2 — Authentication and onboarding
- Audit existing auth flows and Firebase coupling.
- Finalise onboarding information architecture and validation.
- Only then decide and implement the backend migration seam.
- Preserve account recovery, loading, error and accessibility states.

**Exit criteria:** registration, login, logout, recovery and session routing are verified end-to-end against the selected backend.

### Gate 3 — Student shell and dashboard
- Confirm navigation and role-aware destinations.
- Remove or separate social-only navigation from Lenora.
- Wire every visible action to a real destination or explicitly mark it unavailable.
- Verify responsive layouts and empty/loading/error states.

### Gate 4 — Learning foundation
- Audit courses, academic structure, materials, upload and download paths.
- Confirm data model, permissions and offline requirements.
- Build and test the learning workflows before CBT depends on them.

### Gate 5 — CBT and examination operations
- Audit every existing question type and exam workflow.
- Build missing capabilities only after dependency review.
- Verify question import, exam configuration, timer, answer persistence, submission, scoring and result visibility.

### Gate 6 — Academic records and GPA
- Use institution-configurable grading systems.
- Verify credit-unit and cumulative calculations.
- Keep institution policies explicit and testable.

### Gate 7 — Planner, classrooms, admissions and opportunities
Implement each module in dependency order with verified sources and notification behaviour.

### Gate 8 — Administration, security and release
- Complete role and RLS review.
- Test Android and web builds.
- Verify production configuration, crash/error handling and release artefacts.
- Only after acceptance, remove legacy EduSphere-only code from this working branch and prepare a reviewed merge.

## 7. First-gate files to inspect/update

Before changing shared code, inspect:
- `pubspec.yaml`
- `lib/core/constants/app_constants.dart`
- `lib/app.dart`
- `lib/main.dart`
- `lib/theme/app_colors.dart`
- `lib/theme/app_theme.dart`
- `lib/theme/app_text_styles.dart`
- `lib/features/splash/splash_screen.dart`
- `lib/features/onboarding/**`
- `lib/shared/widgets/**`
- Android app label, package ID and build workflow

Any package rename or Android application ID change must be coordinated with Firebase registration and release signing. Do not change the application ID until the replacement backend and app identity plan are confirmed.

## 8. Verification policy

- Run `flutter pub get`, `flutter analyze`, `flutter test` and a release APK build in CI where available.
- The repository tree currently contains no `test/` files; add meaningful tests as the first-gate work begins.
- Verify each stage against explicit acceptance criteria.
- Keep a stage changelog with files changed, behaviour changed, tests run and remaining gaps.
- Do not advance to the next gate while a blocker from the current gate remains unresolved.
