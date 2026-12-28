# Lenora implementation audit

**Base:** `rebrand/lenora-foundation` at `b75ca29ed21e7518d0725e05be42f3cf0d42a76f`  
**Working branch:** `rebrand/lenora-implementation`  
**Audit date:** 2026-12-28  
**Status:** Audit baseline only. No product code or Supabase schema has been changed in this commit.

## Verified repository state

- The repository is a Flutter/Dart application named `lenora`.
- Supabase Flutter is initialized as the app's primary backend in `lib/main.dart`.
- Firebase Core and Firebase Messaging remain dependencies and are initialized for push notifications.
- The authentication adapter in `lib/services/firebase/auth_service.dart` calls Supabase Auth despite its legacy directory name.
- The upload pipeline and storage adapter still import `dart:io` and accept `File`; the upload queue persists a local file path and reconstructs a `File` when processing.
- `FileValidator` also accepts `dart:io File` and hashes by reading from disk.
- The profile screen has visible entries for Downloads, Notes, Certificates and Help & Support without handlers. Its Settings control displays an “isn't available yet” message.
- The profile screen still labels the creator-profile entry “About EduSphere”.
- The academic profile screen still contains EduSphere copy and comments.
- Storage paths are mapped to buckets in `StorageService`; the default fallback sends paths to `academic-resources`. This mapping must be reconciled with actual bucket policies and existing object ownership before changing it.
- No database schema or storage policy changes were made as part of this audit.

## Important discrepancy to resolve

A previous local work report described byte-based uploads, generated Lenora platform icons and a profile editor. Those edits were not present on the GitHub branch at the time of this audit: the remote branch `rebrand/lenora-implementation` did not exist, and the foundation branch still contained the `dart:io File` upload implementation. This branch is therefore being recreated from the verified foundation commit; the uncommitted local changes cannot be represented as already published or reviewed.

## Implementation sequence

### Phase 1 — Web-safe upload foundation
1. Replace file-system-only upload inputs with picker-provided bytes and metadata.
2. Update validation and hashing to operate on bytes.
3. Update queue task lifecycle so retries do not depend on a local path that may not exist in a browser session.
4. Update all picker call sites, including admin and community flows.
5. Verify bucket mapping, ownership paths, MIME types, size limits, duplicate handling, retry and cancellation behavior.
6. Run Flutter format, analyze, unit tests, web build and Android build.

**Acceptance:** no web-targeted code path imports `dart:io`; browser and Android upload journeys both pass; failed and cancelled uploads do not leave orphaned objects.

### Phase 2 — Profile and account journeys
1. Implement editable account details against the existing profile schema.
2. Implement avatar upload and profile refresh.
3. Implement or explicitly hide Downloads, Notes and Certificates until each has a verified destination and data source.
4. Add working Settings and Help & Support destinations.
5. Rename remaining user-facing EduSphere labels to Lenora where appropriate.
6. Verify admin visibility from trusted server-side role data, not user-editable metadata.

**Acceptance:** every visible profile control has a working destination or is intentionally unavailable with a clear disabled state.

### Phase 3 — Backend and security verification
1. Inspect the live schema, triggers, storage buckets and RLS policies.
2. Map each repository operation to an existing table and policy.
3. Verify profile ownership, admin authorization, storage object ownership and private-document access.
4. Make schema or policy changes only through reviewed migrations and test queries.
5. Never expose a service-role/secret key in Flutter code.

**Acceptance:** each user journey is tested with an ordinary account and an authorized admin account; RLS prevents cross-user access.

### Phase 4 — Product audit and release
1. Audit every route, visible button, placeholder and stale brand reference.
2. Verify learning library, university discovery, classrooms, exam preparation and CBT journeys against actual functionality.
3. Run formatting, static analysis, automated tests, web build and Android build.
4. Deploy a preview from this branch and test real sign-up, sign-in, profile, upload, learning and CBT journeys.
5. Submit a reviewable PR; do not merge to `main` without user approval.

## Release gate

Do not describe Lenora as complete or production-ready until all acceptance criteria have evidence. Flutter/Dart execution, live Supabase policy checks and real-device testing must be reported as unverified whenever they have not actually been run.
