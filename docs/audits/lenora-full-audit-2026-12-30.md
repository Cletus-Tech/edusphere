# Lenora full audit — 30 December 2026

## Scope and confidence

Repository: `Cletus-Tech/edusphere`  
Branch: `main`  
Audited commit: `71513b4cba80aa4a691219f9b5c5b81d5fd1d477`

This audit combines CI-based Flutter analysis and tests, targeted source review, Android artifact inspection, and live Supabase policy/data checks. It is not a substitute for hands-on end-to-end testing on multiple physical Android devices or real candidate/admin accounts.

## Verified results

### Build and code quality

- Android release build workflow: **passed**.
- Flutter tests: **23 passed**.
- Flutter analyzer: **0 errors, 0 warnings, 48 informational lint suggestions**.
- Android APK: **60,053,833 bytes (60.1 MB)**.
- APK ABI contents: **arm64-v8a only**.
- GitHub artifact archive: **31,229,100 bytes**.
- APK SHA-256: `78c0cec71a7913851aa619c915462c2b19f00963c0a362514c88e4b62e37e28f`.
- The APK is signed with the Android debug certificate. It is suitable for controlled testing/sideloading, **not a production/public release artifact**. A private release keystore and protected signing secrets are still required.
- The web-preview workflow passed on the immediately preceding web-source commit. The later commit only changes Android packaging configuration.

### Targeted lifecycle and UI-code review

- No `OverlayEntry` usage was found in `lib/`.
- Timer-owning screens/services reviewed cancel their timers during disposal.
- Reviewed camera, LiveKit, animation, and video-controller lifecycle paths include cleanup/disconnect/dispose handling.
- Earlier asynchronous `BuildContext` mounted-guard fixes remain in the audited branch.
- The home billboard stale video-controller race was repaired.
- Home-tab restoration is scoped per authenticated user and resets before a different user's profile is loaded.

### JAMB and learning-content wiring

- Admin dashboard links to the dedicated JAMB question bank, JAMB mock bank, JAMB syllabus importer, and WAEC syllabus importer.
- JAMB mock papers are stored as dedicated exam records with `mockExamBank` metadata and `supportedModes: [mock]`; uploaded mock questions remain tied to that paper.
- Student JAMB mock listing filters for the dedicated mock-bank marker, keeping mock questions out of the ordinary past-question practice list.
- Syllabus imports publish learning materials against the selected subject and create shared CBT taxonomy topics/aspects.
- The student syllabus flow uses subject-linked learning materials.

### Live database checks

The following counts were observed at audit time:

| Check | Result |
|---|---:|
| Questions | 460 |
| Exams | 9 |
| Exam sessions | 16 |
| Exam attempts | 7 |
| Duplicate exam/question text groups | 0 |
| Questions referencing missing exams | 0 |
| Active exams with zero questions | 0 |
| Attempt owner/user identity mismatches | 0 |

Anonymous-role testing of `public.lenora_documents` returned only the public allowlisted collections (such as institutions, faculties, subjects, published learning materials, active exams, and public posts). Private exam sessions and attempts were not exposed in that test.

### Security review

- Lenora document read policy is allowlist-based for public content, with owner/admin access paths for private content.
- Exam-session and exam-attempt write paths are restricted to owners/admins; the attempt-owner mismatch repair was verified.
- Comment-reaction visibility uses a non-recursive helper function.
- The Supabase security advisor still reports:
  - 9 RLS-enabled tables with no policies (these are closed to API access by RLS, but their intended access model should be confirmed before use);
  - 1 anonymous-executable SECURITY DEFINER function, `verify_certificate`, which currently returns public certificate verification fields and should remain public only if that is the intended product behavior;
  - 76 authenticated-executable SECURITY DEFINER functions across the wider shared project; these need function-by-function authorization review, not blanket revocation;
  - leaked-password protection is disabled and should be enabled in Supabase Auth settings.
- The performance advisor reports 98 unindexed foreign keys, 51 auth-RLS initialization-plan findings, 112 unused indexes, and 131 multiple-permissive-policy findings across the shared project. Several Lenora multiple-policy cases are intentional combinations (for example, owner-or-admin visibility), but the shared project needs a separate migration-by-migration performance review. Unused indexes should not be dropped solely from advisor output.

## Remaining product/release gaps

These are not hidden or marked as passed:

1. **CBT question formats:** the enum defines 14 formats, but the current student runner and automatic scorer support only single-choice, true/false, multiple-choice, fill-in-the-blank, and short answer. The other nine formats still need answer-entry UI, validation, and appropriate manual/automatic marking behavior.
2. **AI Tutor:** the current tab is a feature placeholder, not a functioning tutor.
3. **Offline exam sync:** sync-state fields exist, but a complete durable queue/replay/conflict-resolution engine has not been implemented.
4. **End-to-end testing:** 23 automated tests cover selected models, utilities, repositories, and JAMB classification. They do not exercise every screen and admin/student journey against real accounts.
5. **Production signing:** replace the debug certificate with a protected release keystore before public distribution.
6. **Supabase hardening:** enable leaked-password protection and review the shared-project security/performance advisor findings before a wider public launch.
7. **Content readiness:** the JAMB syllabus and novel content still need the intended real source material uploaded and checked; the importer workflow being wired does not mean the content has been populated.

## Audit conclusion

**Build and targeted static/database checks passed, but Lenora is not yet production-release ready.** The 60.1 MB ARM64 APK is a verified test build. The remaining blockers are feature completeness, production signing, Supabase hardening, real content population, and device/account-level end-to-end testing.
