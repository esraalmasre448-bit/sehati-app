# Engineering Runbook — طريق صحتي

## Repository and source of truth
- Repository: https://github.com/esraalmasre448-bit/sehati-app
- Active working branch: `main`.
- Kotlin Android reference: `app/src/main/java/com/sehati/app/`.
- Shared Flutter client: `flutter_app/`.
- API: `server/` (Express + PostgreSQL).
- Migration evidence: `MIGRATION_AUDIT.md`.
- Feature checklist: `docs/FLUTTER_PARITY_MATRIX.md`.
- Read `docs/LESSONS.md` before each implementation batch.

## Standard implementation cycle
1. Read the relevant Kotlin source, Flutter counterpart, API route/schema, parity row and existing tests.
2. State the exact behavior and acceptance criteria before editing.
3. Implement the smallest coherent batch; preserve existing Android identity and data contracts.
4. Add or update regression tests for the behavior and failure paths.
5. Run the relevant CI workflows and inspect every job/step result.
6. Update the parity matrix and migration audit with exact commit/run evidence and remaining device-only checks.
7. Commit to `main` without force-push. Do not call a feature complete while any acceptance gate is unverified.

## Flutter checks
Run from `flutter_app/`:
```sh
flutter pub get
flutter analyze
flutter test
```
Android generated-runner source check:
- Workflow: `.github/workflows/flutter-android-check.yml`
- Verifies workflow YAML, Android API/toolchain setup, generated manifest permissions, dependencies, analyzer, tests, and Java/Kotlin source compilation.
- This workflow does not by itself prove signed APK packaging or real-device behavior.

## Backend checks
- API source and integration workflow: `.github/workflows/admin-migration-check.yml`.
- The workflow validates workflow YAML, installs server dependencies, applies migrations to an ephemeral PostgreSQL 16 database, checks JavaScript syntax and runs authenticated HTTP integration flows.
- Local server scripts are declared in `server/package.json`; `npm run check` runs syntax checks and Node tests.
- Never run migrations against production as part of routine CI.

## Release and platform boundaries
- Signed Android release: `.github/workflows/flutter-android-release.yml` (manual dispatch; requires existing owner-controlled signing secrets and HTTPS API URL).
- Never print, rotate, replace or commit signing/API secrets.
- Keep Android package ID `com.sehati.app`; preserve the existing signing key and monotonic versionCode.
- iOS CI is an unsigned build/check only unless a separately approved Apple signing setup exists.
- Real-device checks remain required for camera, exact alarms, notification permission, lock-screen/audio, reboot/timezone recovery, biometrics, geofencing and app-upgrade installation.
- Do not deploy the API, configure paid infrastructure, or change production services without explicit approval.

## Current evidence boundary (2026-12-26)
- Main contains both the Kotlin reference app and a Flutter client under `flutter_app/`.
- The latest inspected main commit is recorded in the current migration audit / GitHub Actions evidence; always re-fetch current HEAD before the next change.
- The Android source-check workflow and PostgreSQL/API migration validation both passed on the inspected latest commit. This does not imply a signed release APK, production deployment, live object-storage operation, or physical-device verification.


## Patient home parity batch
- Flutter patient dashboard source: `flutter_app/lib/main.dart` (`_Dashboard`).
- Specialty catalogue: `flutter_app/lib/data/specialty_catalog.dart`; specialty directory: `DoctorsPage` in `flutter_app/lib/features/patient/patient_pages.dart`.
- Doctor cards use `SehatiData.doctors()` and open `DoctorDetailPage`. The API endpoint is `GET /api/v1/doctors` and applies active/approved/subscription filters server-side.
- Regression coverage: `flutter_app/test/patient_home_dashboard_test.dart`. Include 360px width and 1.3 text scaling when changing dashboard layout.
- Current parity gaps: location-based ordering in the home doctor strip and remaining Kotlin quick actions. Inline home search is implemented by passing the submitted query to `DoctorsPage`; its query-preservation widget test is in `patient_home_dashboard_test.dart`. Do not change the existing specialty directory design as part of home-only work.
- Latest code commit: `fb30d7fcfcf476276f1ea617840cc8196118f712`. Flutter analyzer, all 48 widget tests, PostgreSQL/API integration, Firestore rules, Firebase Functions and Chat Push Worker checks passed (`52004380352`, `52004380348`, `52004380349`, `52004380364`). Android Java/Kotlin source compilation remains in progress (`52004380396`).

## Patient home nearby sorting (2026-12-26)
- `PatientHomeDoctorsSection` loads approved doctors through `SehatiData.doctors()` and requests location only after the patient taps `رتّب حسب الأقرب إليك`.
- It checks location service/permission, uses last-known location when available and falls back to a bounded current-position request. Denial or failure leaves the directory usable.
- Missing coordinates remain visible at the end; distance labels are shown only for records with coordinates.
- Regression tests: `flutter_app/test/patient_home_doctors_test.dart`; home navigation tests: `flutter_app/test/patient_home_dashboard_test.dart`.
- Latest code commit: `cbd7ac5c8383bf56f6fd1c94b4615485adf1db06`. Flutter analyze and 52 tests passed; PostgreSQL/API, Firestore rules, Firebase Functions and Worker checks passed. Android Java/Kotlin source compilation is pending in run `52005577270`.

- Patient home nearby sorting uses `PatientHomeDoctorsSection` and the doctor API's primary-branch coordinates. Permission is requested only after tapping the nearby control. The clinic directions shortcut opens `PatientClinicDirectionsPage`, then `DoctorBranchesViewPage`, where the existing branch route action launches Google Maps. Queue access opens `PatientAppointmentsPage`.
- New clinic chooser regression test: `flutter_app/test/patient_home_doctors_test.dart`. CI for commit `0274d53668f713993d7a8b691b2bbc754e9c564f` is pending; do not mark the new test as passed until its workflow completes.

- Both the patient-home clinic shortcut and `PatientServicesPage`'s `الوصول إلى العيادة` item must open `PatientClinicDirectionsPage`; verify the regression test in `patient_home_doctors_test.dart` after CI completes.


## Patient-home quick-action route audit (2026-12-26)
- Kotlin quick-action destinations were checked against Flutter: prescriptions → `PatientPrescriptionsPage`; messages → `ConversationListPage`; favorites → `FavoritesPage`; medication/family → `FamilyAndMedicationPage`; health profile → `PatientHealthPage`; family records → `FamilyHealthProfilePage`; queue → `PatientAppointmentsPage`; clinic directions → `PatientClinicDirectionsPage` → doctor/branch selection → map; visit prep/summary → their respective pages.
- The queue widget test previously logged a hit-test warning. Commit `43775fc2fb170be35f770d1890189d7440e45cd8` now scrolls and ensures the actual `ListTile` is visible before tapping, and asserts the destination AppBar. Verify this commit's own CI before counting the correction as passed.
- CI evidence for the preceding commit `9a6f75eff2a17dca72cf35cd627192ccad3d77c3`: 54 Flutter tests and analyzer, PostgreSQL/API integration, Firestore rules, Firebase Functions, Chat Push Worker, specialty artwork restore, and Android Java/Kotlin source compilation all passed. See the exact run links in `MIGRATION_AUDIT.md`.


## Doctor profile photo (2026-12-27)
- Flutter doctor profile: `DoctorProfilePage` selects an image from the gallery, previews it, and supports removal before saving.
- API: `GET/PUT /api/v1/doctor/profile` reads/writes `profile_data.photo`. Accepted formats are JPEG, PNG and WebP; decoded payload limit is 90 KB. Patient doctor-directory results expose the same public photo field.
- Verify with the `Admin migration validation` workflow: profile photo save/read, public directory visibility, invalid base64 rejection and removal; also verify `Flutter Android build check` for analyzer/widget tests. Do not claim completion until the latest commit's workflows pass.

- The shared `DoctorAvatar` reads the bounded base64 photo returned by the approved-doctor directory/favorites/emergency APIs; it also accepts HTTPS image URLs for compatibility. Verify `flutter_app/test/doctor_avatar_test.dart` and the PostgreSQL/API profile-photo round-trip checks after changes.
- Doctor profile name updates use `PUT /api/v1/doctor/profile`; the API updates `users.full_name` and the professional profile in the same SQL statement. The profile GET and patient directory should return the same display name.
- Verified name/photo API round-trip and patient-directory exposure on commit `31fa684484a28d2f16f8874e5e7082c15208831b` (PostgreSQL/API run `52014708655`). Flutter analyzer/widget tests for the name editor passed on `57c58b8d3e237541c0880e9ef9a79c6c81cf1175` (run `52014696330`); Android Java/Kotlin compilation remains tracked by run `52014708598`.

- The same `DoctorAvatar` is used in patient home, directory/details, favorites, emergency, appointment booking, clinic-directions chooser, doctor profile editor and doctor dashboard header. The dashboard fetches `/api/v1/doctor/profile` and refreshes identity after profile editing.
- CI passed for booking avatar (run `52015126991`), clinic-directions avatar (run `52015199081`) and dashboard identity header (run `52015242534`). The initials-fallback refinement and shared profile-editor widget passed analyzer/widget and PostgreSQL/API checks on run `52015642625`; Android source compilation is tracked in run `52015642604`.


## Android workplace geofencing (2026-12-27)
- Flutter's `WorkplaceGeofenceMonitor` keeps foreground detection; Android background detection is bridged through `com.sehati.app/workplace_geofences` to `tool/android_native/WorkplaceGeofenceManager.kt`.
- The native manager registers Play Services ENTER/EXIT geofences, restores after boot/package replacement, tracks overlapping active workplaces, and posts only presence state/workplace ID to `/api/v1/doctor/workplace-presence`.
- Background registration is attempted only when `Geolocator.checkPermission()` reports `LocationPermission.always`. The doctor sees a separate explanation and can open app settings or decline. No route history or raw coordinates are sent.
- Limited background API credentials are encrypted by `WorkplaceGeofenceAuthStore` using Android Keystore; Flutter refresh-token rotation updates the native credentials. Logout removes geofences and clears the native credential store.
- Workflow `.github/workflows/flutter-android-check.yml` copies the native source into its generated Android runner, injects manifest receivers/permissions and the method channel, and checks the native contract before compilation.
- Verify the latest `Flutter Android build check` before treating compilation as passed. Physical-device tests remain required for Always permission, ENTER/EXIT delivery, reboot restoration, token rotation, permission revocation and OEM battery restrictions.

- CI initially caught that the generated Android runner copied the geofence manager without its Keystore credential-store companion or an explicit Play Services Location dependency. The workflow now copies both Kotlin files and declares `com.google.android.gms:play-services-location`; the corrected run is pending.

- Geofence registration requires both precise `ACCESS_FINE_LOCATION` and the OS Always/background grant. If the user accepts the app explanation but postpones the OS grant, keep foreground monitoring and retry native registration when the app resumes after settings changes. A deliberate in-app decline or logout clears the registration and encrypted credentials.
- Every re-registration/reboot restoration resets the active workplace set and submits OFFSITE before installing initial ENTER triggers, preventing stale AT_WORK presence from surviving changed configuration or reboot.

## Android specialty directory crash repair (2026-12-28)
- Crash evidence from device: Compose resource decode threw `NullPointerException` while casting to `BitmapDrawable` in `SpecialtyHeroArt`, called by `AllSpecialtiesScreen`. The report labels the failing resource `res/ui.jpg`.
- Repair branch: `fix/android-specialty-hero-resource-crash`. Header art now uses the bundled vector resource `app/src/main/res/drawable/specialties_hero.xml`; `Specialties.kt` references `R.drawable.specialties_hero`. Original `sehati_specialties_hero.jpg` and specialty tile artwork remain unchanged.
- Before release: run Android compilation and signed APK build with the existing owner-approved keystore only; verify certificate SHA-256 against the approved fingerprint; inspect APK resources; install over the existing app; tap “عرض كل التخصصات” on a physical device and inspect logcat for any remaining crash.
- Do not call this issue resolved until the Android build is green and the physical-device navigation test passes. Do not create or substitute a signing key.


## Android release Lint runtime (2026-12-28)
- The signed release workflow uses Temurin JDK 21 for the generated Flutter Android Gradle build and Android Lint. The previous JDK 17 runtime caused `:image_picker_android:lintVitalAnalyzeRelease` to crash when the Lint Java parser called `java.util.List.removeLast()`.
- Keep Lint enabled. Verify the runtime with the workflow's `Verify Android build runtime` step, then confirm the signed APK's certificate fingerprint matches the owner-approved key before publishing.
- A green Flutter source compile is not a substitute for a successful signed release build; confirm the release workflow reaches APK artifact upload.
