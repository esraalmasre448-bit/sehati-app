# Sehati Flutter feature parity tracker

This checklist is a migration control document, not a claim that features are already implemented.

## Baseline
- Native reference: Kotlin + Jetpack Compose, `com.sehati.app`.
- Shared target: Flutter under `flutter_app/`.
- Existing Firebase Auth / Firestore and Cloudflare Worker remain production references.
- Never migrate production records or change production rules as part of scaffold work.

## Feature parity matrix

| Area | Native reference | Flutter target | Acceptance evidence |
|---|---|---|---|
| App shell / Arabic RTL / theme | MainActivity, SehatiTheme, Home | In progress | RTL layout tests on Android and iOS |
| Onboarding | Onboarding.kt | Not started | First-run, returning-user, accessibility tests |
| Sign-in / registration / email verification | AuthScreen.kt, Account.kt | Not started | Firebase Auth integration tests; patient/doctor/clinic roles |
| Patient home and services | PatientHome.kt, PatientServicesHub.kt | Not started | Screen and navigation tests |
| Doctor home and analytics | DoctorHome.kt, DoctorAnalytics.kt | Not started | Role-gated flows and metrics tests |
| Doctor directory / search / specialties | Doctors.kt, DoctorSearchUi.kt, Specialties.kt, SpecIcons.kt | Not started | Syria specialty catalogue, search/filter tests |
| Doctor profile / clinic branches | DoctorProfileUi.kt, ClinicBranches.kt | Not started | Profile, branch, availability tests |
| Appointment booking | Booking.kt, Booking2.kt, QueueBooking.kt | Not started | Authenticated booking integration tests |
| Queue status / appointments | MyAppointmentsUi.kt, Renewal.kt | Not started | Concurrency, cancellation, queue integrity tests |
| Prescriptions | Prescriptions.kt, PatientPrescriptions.kt | Not started | Doctor authorization and patient read tests |
| Patient health profile / visit summary | PatientHealthProfile.kt, PatientVisitPreparation.kt, PatientVisitSummary.kt | Not started | Privacy and sharing permission tests |
| Family profiles | FamilyProfiles.kt | Not started | Guardian/beneficiary authorization tests |
| Chat / messages | Messages.kt, MessagesUi.kt | Not started | Conversation membership and push tests |
| Notifications | Notifs.kt, PushNotifications.kt, NotificationPermission.kt | Not started | Android and iOS permission/device tests |
| Medication plans / reminders | MedicationPlans.kt, MedicationReminderScheduler.kt | Not started | Time-zone, daylight-saving, reboot and iOS scheduling tests |
| Workplace location / geofencing | DoctorWorkplaceGeofencing.kt, DoctorWorkplacePermissionGate.kt | Not started | Platform-specific consent, background behavior, battery tests |
| Biometrics / app lock | AppLock.kt | Not started | Android BiometricPrompt and iOS LocalAuthentication tests |
| Favorites / photos | PatientFavorites.kt, Photo.kt | Not started | Storage access, upload, deletion and privacy tests |
| Privacy / account / settings | Privacy.kt, Settings.kt, Validate.kt | Not started | Export/delete/account-security tests |
| Admin / subscriptions / payments | Admin*.kt, AdminPayment.kt, Renewal.kt | Not started | Explicit admin authorization and billing tests |
| Emergency | Emergency.kt | Not started | Clear emergency disclaimer and validated local contact data |
| Backend integration | Firebase Functions, Firestore rules/indexes, Cloudflare Worker | Not started | Contract tests; no direct client privilege escalation |

## Release gates
1. Every applicable row has implementation and automated tests.
2. Firebase iOS app registration and platform config are added securely; no private credentials in Git.
3. Firestore rules, indexes, Functions, and Worker contracts are tested without weakening production security.
4. Android and iOS permission/lifecycle behavior is tested on real devices.
5. Security, privacy, accessibility, Arabic RTL, and failure-state review passes.
6. Release artifacts are built and checksums recorded; iOS signing/App Store submission requires owner-controlled Apple Developer enrollment and signing.

## Current honest status
The Flutter directory currently contains a starter home screen only. It has no Firebase integration or real user workflows. This tracker must be updated only when implementation and evidence exist.
