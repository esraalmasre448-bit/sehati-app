# Sehati Flutter Migration — Baseline Assessment

## Goal
Create one shared Flutter codebase that produces separate Android and iOS app binaries while preserving the existing product behavior and Firebase data. The existing Kotlin/Jetpack Compose Android application remains intact during migration.

## Repository baseline inspected
- Existing repository: `esraalmasre448-bit/sehati-app`
- Baseline branch: `main`
- Baseline commit: `b50f7ad42873dcdd06720860dd2431849626e409`
- Existing Android application ID: `com.sehati.app`
- Existing Android UI: Kotlin + Jetpack Compose + Material 3.
- Android compile SDK 34, min SDK 24, Java/Kotlin target 17.
- Firebase Android dependencies currently include Authentication, Cloud Firestore, and Firebase Messaging.
- Google Play Services Location is used.
- Android manifest declares fine/coarse/background location, notifications, biometric, boot receiver, medication reminder receiver, workplace geofence receivers, and an FCM messaging service.
- Existing project has a substantial native Kotlin feature set under `app/src/main/java/com/sehati/app`, including authentication, patient/doctor flows, appointments, queues, prescriptions, family profiles, health profiles, chat, notifications, medication reminders, geofencing, specialties, and account management.
- Backend assets already exist in Firebase Functions, Firestore rules/indexes, and a Cloudflare push worker.

## Migration safety rules
1. Do not delete, rename, or rewrite the current Android app during the migration.
2. Do not change production Firebase data, Firestore rules, Cloudflare endpoints, or deployed services as part of the initial Flutter scaffold.
3. Do not migrate patient records or request production credentials in source control.
4. Keep current Android releases buildable until Flutter parity is demonstrated.
5. Treat medical data, authentication, account deletion, subscriptions, notifications, location/geofencing, and background medication reminders as high-risk parity areas requiring explicit tests.
6. Keep secrets in GitHub Actions secrets or platform secret stores; never commit service-account JSON, signing keys, provisioning profiles, or API tokens.

## Proposed target layout
- `flutter_app/`: new Flutter application, isolated from the existing Android app.
- `flutter_app/lib/`: feature-first modules and shared design system.
- `flutter_app/test/`: unit and widget tests.
- `docs/FLUTTER_PARITY_MATRIX.md`: feature-by-feature parity tracking.
- Existing `app/`, `functions/`, `firestore.rules`, `firestore.indexes.json`, and `cloudflare-push/` remain the reference implementation and backend.

## Migration phases
### Phase 0 — Baseline and inventory
- Record native architecture, Firebase collections, API contracts, permissions, background work, and user journeys.
- Build a parity matrix before implementing features.

### Phase 1 — Isolated Flutter scaffold
- Add Flutter app without changing existing Android source.
- Establish app identity, Arabic RTL, theme tokens, routing, environment configuration, and test/build workflows.
- Verify Android Flutter build first; iOS build/signing requires macOS/Xcode and Apple Developer setup.

### Phase 2 — Shared foundations
- Firebase Auth and Firestore integration with platform-specific configuration.
- Typed repositories/models, error handling, secure session handling, and localization.
- No production writes until emulator/staging tests pass.

### Phase 3 — Feature migration
- Migrate onboarding/authentication, patient/doctor profiles, search/specialties, booking/queues, prescriptions, health/family profiles, chat, notifications, subscriptions, and account settings.
- Replace Android-only background/location APIs with supported cross-platform implementations and validate iOS permission behavior.

### Phase 4 — Verification and release
- Run automated tests and Android/iOS device tests.
- Compare each critical flow against the Kotlin reference.
- Release only after parity, privacy/security review, and store compliance checks.

## Known platform-specific work
- Android geofencing, boot receivers, biometric APIs, scheduled medication reminders, and FCM service cannot be copied directly to iOS; each needs an iOS-aware implementation and permission/lifecycle design.
- iOS builds and App Store signing cannot be completed by a Linux-only CI runner; a macOS/Xcode runner and Apple Developer account are required.
- Firebase project configuration must include the iOS app registration and `GoogleService-Info.plist`; do not commit secrets or provisioning credentials.

## Current status (2026-12-14, latest branch head `6a92ce5e3a1c8b53f99194d21f762648b9f27b5f`)
The branch contains a partial Flutter app under `flutter_app/`: Arabic RTL Material 3 shell, Firebase initialization fallback, email/password auth and verification UI, patient navigation, doctor directory/search/detail, health profile, read-only patient appointments/prescriptions, family-member and medication-plan UI, authenticated booking request UI, and a doctor/clinic appointment dashboard. These are partial migrations, not feature parity.

Latest Android CI run `49368677260` passed end-to-end through release APK build and artifact upload. Artifact `sehati-flutter-android-apk` (ID `16798739738`) is available until 2026-12-28. Latest iOS CI run `49368677356` passed analysis, widget tests, and an unsigned iOS release build. This is not a signed IPA or App Store-ready build.

Production Firebase data, rules, and deployed backend services have not been intentionally changed by this Flutter scaffold. The Kotlin Android app remains the reference and must stay intact. The Firestore contract and parity matrix are the source of truth for access boundaries and remaining migration work.
