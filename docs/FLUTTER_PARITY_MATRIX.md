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
| App shell / Arabic RTL / theme | MainActivity, SehatiTheme, Home | Partial: Material 3 shell, Arabic locale/RTL, patient navigation | RTL layout tests on Android and iOS |
| Onboarding | Onboarding.kt | Not started | First-run, returning-user, accessibility tests |
| Sign-in / registration / email verification | AuthScreen.kt, Account.kt | Partial: email/password registration, sign-in, reset, verification email; role stored but role-gated routing incomplete | Firebase Auth integration tests; patient/doctor/clinic roles |
| Patient home and services | PatientHome.kt, PatientServicesHub.kt | Not started | Screen and navigation tests |
| Doctor home and analytics | DoctorHome.kt, DoctorAnalytics.kt | Not started | Role-gated flows and metrics tests |
| Doctor directory / search / specialties | Doctors.kt, DoctorSearchUi.kt, Specialties.kt, SpecIcons.kt | Partial: approved-doctor query, text search, limited specialty chips, detail page | Syria specialty catalogue, search/filter tests |
| Doctor profile / clinic branches | DoctorProfileUi.kt, ClinicBranches.kt | Not started | Profile, branch, availability tests |
| Appointment booking | Booking.kt, Booking2.kt, QueueBooking.kt | Not started | Authenticated booking integration tests |
| Queue status / appointments | MyAppointmentsUi.kt, Renewal.kt | Not started | Concurrency, cancellation, queue integrity tests |
| Prescriptions | Prescriptions.kt, PatientPrescriptions.kt | Partial: patient read-only list wired to Firestore; full prescription workflow not migrated | Doctor authorization and patient read tests |
| Patient health profile / visit summary | PatientHealthProfile.kt, PatientVisitPreparation.kt, PatientVisitSummary.kt | Partial: basic patient health profile read/write UI; visit preparation/summary and consent flows not migrated | Privacy and sharing permission tests |
| Family profiles | FamilyProfiles.kt | Partial: patient-owned family member list/create/delete wired to existing rules | Guardian/beneficiary authorization tests |
| Chat / messages | Messages.kt, MessagesUi.kt | Not started | Conversation membership and push tests |
| Notifications | Notifs.kt, PushNotifications.kt, NotificationPermission.kt | Not started | Android and iOS permission/device tests |
| Medication plans / reminders | MedicationPlans.kt, MedicationReminderScheduler.kt | Partial: patient-owned medication plan create/read/archive/enable-disable; no OS alarm scheduling or notifications yet | Time-zone, daylight-saving, reboot and iOS scheduling tests |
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

## Current honest status (2026-12-14)
The Flutter branch contains an early shared-app foundation: Arabic RTL Material 3 shell, Firebase initialization fallback, email/password authentication UI, patient navigation, doctor directory/search/detail, basic health profile, read-only patient appointments/prescriptions, patient-owned family member management, medication-plan create/read/archive/enable-disable UI, authenticated patient booking through the existing HTTPS function, and a role-routed doctor/clinic appointment dashboard. These screens remain partial migrations. These are partial migrations, not feature parity. Medication plans do not yet schedule native alarms or notifications.

Android CI run `49366347433`: dependency installation, analyzer, and widget tests passed; release APK build was still running at last inspection. iOS CI run `49366377640` was queued. No signed iOS distribution build or verified production-connected release exists.

Booking creation remains server-only and is not exposed as a working Flutter flow. Chat, family profiles, doctor dashboard, subscriptions/payments, reminders, notifications, geofencing, biometrics, admin, emergency, privacy/account-management parity, and most native screens remain unimplemented. Firebase platform configuration is also not confirmed in this branch.

Do not label this branch production-ready or merge it over the Kotlin app until every release gate above has evidence.
