# Lenora

**Learn. Grow. Achieve.**

Lenora is a Flutter education platform for academic discovery, learning
resources, examination preparation, and student community features.

## Getting started

Install Flutter 3.29.3 or newer, then run:

```bash
flutter pub get
flutter run
```

The app uses the Supabase URL and publishable key in
`lib/services/supabase/supabase_config.dart`. The publishable key is intended
for client use; database and storage security must be enforced by Supabase RLS
and storage policies. **Never place a service-role key in this application.**

Firebase is retained only as the optional push-notification transport. Add the
platform Firebase configuration to enable FCM; authentication, database access,
and file storage use Supabase. A missing Firebase configuration should not
prevent building the application.

## Useful commands

```bash
flutter analyze
flutter test
flutter build web --release --base-href "/edusphere/"
flutter build apk --release
```

The GitHub Actions workflow publishes the Lenora web preview from
`rebrand/lenora-foundation` and `rebrand/lenora-implementation`.

## Architecture and current status

Screens call feature repositories and services. Supabase is the application
backend; `lib/services/firebase/` still contains compatibility-oriented file
paths, while Firebase Core/Messaging is limited to notifications. Upload
selection and storage use byte buffers so the web implementation does not
depend on `dart:io File`.

See [`docs/LENORA_PRODUCT_AUDIT.md`](docs/LENORA_PRODUCT_AUDIT.md) for the
current feature inventory, verified gaps, backend migration constraints, and
release gates. Historical stage notes remain under `docs/`; they are not proof
that a feature or production policy is currently working.

## Platform identity compatibility

The Android, iOS, and Linux application identifiers remain
`com.cletustech.edusphere` while the existing provider registrations and
upgrade path are unresolved. Do not change them without matching provider
configuration and owner approval.
