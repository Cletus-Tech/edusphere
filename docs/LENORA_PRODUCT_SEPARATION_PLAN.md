# Lenora — Product Rebuild and Separation Plan

**Parent company:** Cletus Tech  
**Product:** Lenora  
**Purpose:** Education, academic management and examination preparation  
**Backend direction:** Shared Cletus Tech Supabase project, with product-scoped data and strict Row Level Security.

## Migration safety

The existing EduSphere repository is preserved on the `backup/edusphere-before-lenora` branch. This work is being prepared on `rebrand/lenora-foundation`. Do not delete or overwrite the default branch until the Lenora replacement has been built, tested, and explicitly reviewed.

## Product scope

- Student onboarding, profiles and academic dashboard.
- University and secondary education journeys.
- Admissions information and examination preparation.
- Course catalogue, learning materials, lessons and tutorials.
- CBT engine, question bank, timed assessments and results.
- GPA and academic progress tracking.
- Timetable, study planning and reminders.
- Instructor and institution administration.
- Product-specific administration and reporting.

## Shared platform services

Lenora will use the existing Cletus Tech Supabase project for authentication and approved shared services. Academic tables should be grouped under a dedicated `lenora` schema where practical. Existing `public` academic tables must be inventoried and mapped before migration; do not rename or drop them blindly.

Shared identity does not imply shared privileges. Enforce app membership and role permissions in database policies and server-side functions. Never expose a Supabase service-role key in browser or mobile clients.

## Repository transition

1. Preserve the existing EduSphere source on the backup branch.
2. Inventory the Flutter application, platform files, Firebase dependencies, assets, build workflows and existing screens.
3. Map reusable academic features against the CreatorVerse Supabase academic modules.
4. Replace the old EduSphere implementation with Lenora only after the replacement baseline is ready.
5. Configure Lenora's Supabase client using public/publishable credentials and environment configuration.
6. Add tests for authentication, RLS boundaries, core academic workflows and builds.
7. Deploy to a separate Lenora Vercel/mobile pipeline only after build and smoke tests pass.

## Explicitly out of scope

Social feed and creator networking belong to Vibora. Private messaging and calling belong to Linkora. Product listings, checkout, vendor management and advertising campaigns belong to Shopora. Lenora may link to these products but must not own their core workflows.

## Current status

Planning and repository safety branches created. No existing application files, production deployments, Firebase resources, Supabase tables or policies have been deleted or changed by this plan.
