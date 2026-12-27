| Favorites / photos | PatientFavorites.kt, Photo.kt | Partial: PostgreSQL-backed favorites list/add/remove is implemented and owner-scoped; photo parity remains separate/unverified | Ownership, approved-doctor filtering, duplicate and photo-storage tests || Chat / messages | Messages.kt, MessagesUi.kt | Partial: conversation list, create/open conversation, message history and send flow are present through the authenticated API; notification/background delivery and device review remain | Conversation membership, unread state, delivery and lifecycle tests || Prescriptions | Prescriptions.kt, PatientPrescriptions.kt | Partial: patient reads prescription/lab documents and can hide their own copy; doctor issue flow and API authorization are implemented, but complete parity and device review remain | Doctor ownership, patient visibility, hide isolation and API integration tests || Queue status / appointments | MyAppointmentsUi.kt, QueueBooking.kt | Partial: `PatientAppointmentsPage` loads appointments, displays queue status, supports refresh and cancellation; verify end-to-end booking/queue lifecycle and device behavior | PostgreSQL concurrency/queue integrity and device tests || Patient home and services | PatientHome.kt, PatientServicesHub.kt | Partial: specialty shortcuts, API-backed doctors, inline search, opt-in nearby ordering, queue, clinic directions, and routes for all remaining Kotlin patient-home quick actions are present. Route existence is audited; full flow parity/device acceptance remains open. | 54 Flutter tests + analyzer, PostgreSQL/API, Firestore, Functions, Worker, specialty artwork and Android Java/Kotlin compile passed on `9a6f75eff2a17dca72cf35cd627192ccad3d77c3` (runs `52010050931`, `52010050948`, `52010050874`, `52010050848`, `52010050842`, `52010050890`). Queue test hit-target hardening in `43775fc2fb170be35f770d1890189d7440e45cd8` is awaiting its own CI. Physical-device review remains |# Sehati Flutter feature parity tracker

This checklist is a migration control document, not a claim that features are already implemented.

## Baseline
- Native reference: Kotlin + Jetpack Compose, `com.sehati.app`.
- Shared target: Flutter under `flutter_app/`.
- Existing Firebase Auth / Firestore and Cloudflare Worker remain production references.
- Never migrate production records or change production rules as part of scaffold work.

## Feature parity matrix

| Area | Native reference | Flutter target | Acceptance evidence |
|---|---|---|---|
| App shell / Arabic RTL / theme | MainActivity, SehatiTheme, Home | Partial: Material 3 shell, Arabic locale/RTL, patient navigation | RTL layout tests on Android and iOS |
| Onboarding | Onboarding.kt | Implemented: account-specific first-run patient/doctor/clinic guide with skip, next, finish and locally persisted seen state | `flutter analyze` and all 45 widget tests passed in run 52000701908; physical-device accessibility/layout review remains |
| Sign-in / registration / email verification | AuthScreen.kt, Account.kt | Partial: patient Flutter flow includes email/password registration, login, reset and API one-time-code verification; confirmation-password validation, optional E.164 phone validation and senior-accessibility mode are covered by widget tests. SMTP delivery remains blocked until configured; doctor/clinic approval and entitlement gates remain in the provider batch | SMTP delivery verification; patient auth phone/form/accessibility device review; doctor/clinic approval and entitlement gates |
| Patient home and services | PatientHome.kt, PatientServicesHub.kt | Partial: eight featured specialty shortcuts, API-backed doctor cards/details, emergency/services navigation, inline doctor search, opt-in nearby ordering, queue access, and a doctor-to-branch directions flow are implemented. Other Kotlin home quick actions still need action-by-action verification. | Latest full passing set on `bc25d790440895b449c6c2760e9d5ac6b7fe3525`: 50 widget tests + analyzer, PostgreSQL/API, Firestore, Functions, Chat Push Worker, specialty-artwork restore and Android Java/Kotlin build passed (runs `52005563854`, `52005563873`, `52005563859`, `52005563868`, `52005563850`, `52005563924`). The subsequent clinic chooser test and docs are pending CI. Physical-device review remains |
| Doctor home and analytics | DoctorHome.kt, DoctorAnalytics.kt | Partial: appointment dashboard with status counts and client-side status updates; Firestore authorization for status changes and role/approval gating are not verified; analytics not migrated | Role-gated flows, trusted status transitions, and metrics tests |
| Doctor directory / search / specialties | Doctors.kt, DoctorSearchUi.kt, Specialties.kt, SpecIcons.kt | Partial: approved-doctor query, text search, limited specialty chips, detail page | Syria specialty catalogue, search/filter tests |
| Doctor profile / clinic branches | DoctorProfileUi.kt, ClinicBranches.kt | Partial: Flutter profile editor supports editable display name, core professional fields, schedule/availability, branch management, workplace configuration and profile photo select/preview/remove; patient home, directory/details, emergency and favorites render the public photo | PostgreSQL/API, Flutter analyzer and widget suite passed on `422218b642a3c47241b77e3e600dd2bc028b8927` (run `52014563933`); Android source compilation and device review remain |
| Appointment booking | Booking.kt, QueueBooking.kt | Partial: Flutter `AppointmentBookingPage` uses the authenticated PostgreSQL API with branch selection, family beneficiary, visit type and notes. The server enforces doctor approval/subscription/availability, branch schedules, daily capacity, duplicate prevention and queue allocation; client-side Firestore slot writes are not used. Live queue estimate is handled separately by the queue-status feature | Flutter widget tests for branch/family payload and closed days; PostgreSQL booking/authorization/capacity integration tests; physical-device review |
| Queue status / appointments | MyAppointmentsUi.kt, Renewal.kt | Not started | Concurrency, cancellation, queue integrity tests |
| Prescriptions | Prescriptions.kt, PatientPrescriptions.kt | Partial: patient read-only list wired to Firestore; full prescription workflow not migrated | Doctor authorization and patient read tests |
| Patient health profile / visit summary | PatientHealthProfile.kt, PatientVisitPreparation.kt, PatientVisitSummary.kt | Partial: basic patient health profile read/write UI; visit preparation/summary and consent flows not migrated | Privacy and sharing permission tests |
| Family profiles | FamilyProfiles.kt | Partial: patient-owned family member list/create/delete wired to existing rules | Guardian/beneficiary authorization tests |
| Chat / messages | Messages.kt, MessagesUi.kt | Not started | Conversation membership and push tests |
| Notifications | Notifs.kt, PushNotifications.kt, NotificationPermission.kt | جزئي — authenticated SSE remains the foreground path; opt-in UnifiedPush background delivery is implemented for Android, pending server VAPID secrets, ntfy distributor setup and device validation | Android background/force-stop/OEM checks; iOS foreground/device checks (background push not supported by this connector) |
| Medication plans / reminders | MedicationPlans.kt, MedicationReminderScheduler.kt | جزئي — Flutter medication plans persist locally and synchronize separately; Android native one-shot exact alarms per dose, offline alert path, dose actions/log and boot/date/time/timezone restoration are implemented and contract/CI-tested | Physical Android exact-alarm, notification/full-screen permission and OEM behavior; iOS native reminder parity |
| Workplace location / geofencing | DoctorWorkplaceGeofencing.kt, DoctorWorkplacePermissionGate.kt | جزئي — Flutter foreground monitoring plus Android Play Services ENTER/EXIT geofence bridge, explicit in-app consent and Android Always-permission gate; encrypted native API credentials, token-refresh synchronization and boot/package restoration are implemented; CI and physical-device validation pending | Flutter Android background geofence migration, background permission lifecycle, reboot/device/battery validation; iOS capability decision |
| Biometrics / app lock | AppLock.kt | Not started | Android BiometricPrompt and iOS LocalAuthentication tests |
| Favorites / photos | PatientFavorites.kt, Photo.kt | Not started | Storage access, upload, deletion and privacy tests |
| Privacy / account / settings | Privacy.kt, Settings.kt, Validate.kt | Not started | Export/delete/account-security tests |
| Admin / subscriptions / payments | Admin*.kt, AdminPayment.kt, Renewal.kt | Not started | Explicit admin authorization and billing tests |
| Emergency | Emergency.kt | Not started | Clear emergency disclaimer and validated local contact data |
| Backend integration | Firebase Functions, Firestore rules/indexes, Cloudflare Worker | Partial: booking UI calls an assumed Firebase Functions URL; production endpoint and request contract are unverified; other backend workflows remain unmigrated | Contract tests; no direct client privilege escalation |

## Release gates
1. Every applicable row has implementation and automated tests.
2. Firebase iOS app registration and platform config are added securely; no private credentials in Git.
3. Firestore rules, indexes, Functions, and Worker contracts are tested without weakening production security.
4. Android and iOS permission/lifecycle behavior is tested on real devices.
5. Security, privacy, accessibility, Arabic RTL, and failure-state review passes.
6. Release artifacts are built and checksums recorded; iOS signing/App Store submission requires owner-controlled Apple Developer enrollment and signing.

## Current honest status (2026-12-14, latest branch head `6a92ce5e3a1c8b53f99194d21f762648b9f27b5f`)
The Flutter branch contains an early shared-app foundation: Arabic RTL Material 3 shell, Firebase initialization fallback, email/password authentication UI, patient navigation, doctor directory/search/detail, basic health profile, read-only patient appointments/prescriptions, patient-owned family member management, medication-plan create/read/archive/enable-disable UI, authenticated patient booking through the existing HTTPS function, and a role-routed doctor/clinic appointment dashboard. These screens remain partial migrations. These are partial migrations, not feature parity. Medication plans do not yet schedule native alarms or notifications.

Latest Android CI run `49368677260` completed successfully: Flutter setup, Android runner generation, dependency install, analyzer, widget tests, release APK build, and artifact upload all passed. Artifact `sehati-flutter-android-apk` (ID `16798739738`) is available until 2026-12-28. Latest iOS CI run `49368677356` completed successfully: Flutter setup, iOS runner generation, dependency install, analyzer, widget tests, and unsigned iOS release build passed. This is not a signed IPA or App Store-ready build.

Chat, full family health records and beneficiary consent, subscriptions/payments, native medication alarms, push notifications, geofencing, biometrics, admin, emergency, privacy/account-management parity, and most native screens remain unimplemented. Firebase Android/iOS platform configuration is not confirmed in this branch. The current booking URL is hard-coded in the Flutter screen and must be checked against the deployed function before use. The doctor dashboard writes appointment status directly from the client; this must be validated against Firestore rules and preferably moved behind a trusted backend transition before release.

Do not label this branch production-ready or merge it over the Kotlin app until every release gate above has evidence.


## Patient home parity update (2026-12-26)

- Flutter dashboard includes the eight featured specialties from Kotlin and a live doctor/clinic strip sourced from the authenticated API.
- Specialty shortcuts reuse the existing directory with an initial specialty filter; the specialty directory UI and artwork were left untouched.
- Doctor cards use only API-returned records and open the existing doctor detail page. The API itself restricts the list to active, approved, actively subscribed doctors.
- Inline home search now opens the existing directory with the submitted query prefilled; a regression test verifies query preservation.
- All 48 widget tests and `flutter analyze` passed on `fb30d7fcfcf476276f1ea617840cc8196118f712` (run `52004380352`); PostgreSQL 16 migrations/API integration, Firestore rules, Firebase Functions and Chat Push Worker checks also passed. Android Java/Kotlin compilation is pending in run `52004380396`.
- Home-strip distance ordering, queue access, and clinic branch directions are implemented. Remaining patient-home parity: verify every other Kotlin quick action against its Flutter destination and complete physical-device visual review.


### Patient home follow-up — 2026-12-26
- Search carries its query into the existing doctor directory.
- Nearby ordering is opt-in; permission is requested only after an explicit tap. Missing coordinates remain visible and are not assigned distances.
- Queue/appointments and clinic directions shortcuts now navigate to their existing Flutter equivalents.
- 52 Flutter tests and analyzer passed; PostgreSQL/API, Firestore rules, Functions and Worker checks passed. Android Java/Kotlin compile run `52005577270` remains in progress; no APK/device acceptance is claimed.


### Patient home nearby and clinic route actions — 2026-12-26

- The home doctor strip uses the primary branch `latitude`/`longitude` already returned by the authenticated doctors API. It requests location only after an explicit tap, sorts by real distance, leaves unlocated doctors visible at the end, and omits unknown distance labels.
- The queue shortcut opens the existing appointments page, where the user can view queue status.
- The clinic directions shortcut opens an API-backed doctor chooser, then branch details; each branch route action opens Google Maps using branch coordinates or address.
- Regression coverage was added for distance ordering, missing coordinates, opt-in location access, and the doctor chooser. Latest code CI on the earlier complete batch passed 50 tests and Android compile; the new chooser test is awaiting its own CI result.

- The services-hub `الوصول إلى العيادة` item now opens the same real doctor → branch → map flow as the home shortcut. A regression test verifies the hub navigation; latest code commit `a99bbd31b799b82d9756c58bac7c6d6c143e06b8` awaits CI.


## Patient-home quick-action audit and verified CI — 2026-12-26

- Audited the Kotlin `PatientHome.kt` shortcuts against the Flutter dashboard and `PatientServicesPage` destinations. Flutter has concrete routes for prescriptions (`PatientPrescriptionsPage`), conversations (`ConversationListPage`), favorites (`FavoritesPage`), medication plans and family members (`FamilyAndMedicationPage`), patient health profile (`PatientHealthPage`), family health records (`FamilyHealthProfilePage`), queue/appointments (`PatientAppointmentsPage`), clinic directions (`PatientClinicDirectionsPage` → doctor branches → map), visit preparation (`VisitPreparationPage`) and visit summary (`VisitSummaryPage`). These routes exist; this route audit is not a claim of full feature parity or physical-device acceptance.
- The patient health profile and personal account/contact profile are separate Flutter pages. The services hub exposes health profile; the bottom account tab exposes personal account data.
- Medication plans are saved and scheduled locally before optional API synchronization. Native Android alarms are one-shot and offline-capable by contract tests; exact-alarm/notification permission and OEM behavior still require real-device validation.
- On commit `9a6f75eff2a17dca72cf35cd627192ccad3d77c3`, Flutter analyzer and all **54 widget tests** passed (run [52010050931](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050931)); PostgreSQL 16 migrations/API integration passed in the same run. Firestore rules [52010050948](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050948), Android Java/Kotlin source compilation [52010050874](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050874), Firebase Functions [52010050848](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050848), Chat Push Worker [52010050842](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050842), and specialty artwork restore [52010050890](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050890) also passed.
- The queue-shortcut test emitted a hit-test warning despite passing, so its tap target and destination assertion were hardened in commit `43775fc2fb170be35f770d1890189d7440e45cd8`. CI for that newer commit was queued when this note was written; do not attribute the 54-test result to that test-only follow-up until its own run completes.
- Android workflow compiles Java/Kotlin sources without packaging an APK. No signed APK, upgrade-install test, production deployment, or physical-device visual review is claimed.


### Workplace geofencing bridge — 2026-12-27
- Added `WorkplaceGeofenceManager.kt`, `WorkplaceGeofenceReceiver` and `WorkplaceGeofenceBootReceiver` to the generated Android runner through the Android CI workflow.
- The Flutter monitor syncs authenticated doctor workplace configuration only when Android reports the explicit Always location permission. The UI explains background behavior and offers app settings without blocking foreground monitoring.
- Background requests contain no raw coordinates: only `AT_WORK`/`OFFSITE` and an API-owned workplace ID are sent. Native session credentials are encrypted with Android Keystore and updated after refresh-token rotation.
- Workflow contract checks and Android source compilation are pending on the latest commit. Real-device geofence transition, reboot, permission revocation and OEM battery behavior remain unverified.
