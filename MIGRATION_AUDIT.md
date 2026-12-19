# MIGRATION_AUDIT — Kotlin to Flutter

Baseline checked: `main` (Kotlin) against `migration/ios-flutter-bootstrap` (Flutter).
Audit rule: a Flutter screen or route is marked **جزئي** unless its complete user flow, persistence, authorization, error handling and platform behavior are verified. File-name similarity alone is not feature parity.

## Kotlin source inventory (53 files)

| Kotlin source | Flutter counterpart / evidence | Status |
|---|---|---|
| Account.kt | auth/account flows | جزئي — audit individual profile/settings flows |
| Admin.kt | admin dashboard, account search, approval, subscriptions, renewals, audit logs, settings and monitoring | جزئي — major admin workflows are implemented and CI-tested; some operational/storage tools remain |
| AdminPayment.kt | admin settings, contact/payment instructions, cash subscription grant and payment history | جزئي — QR image upload/storage remains unavailable |
| AdminPlus.kt | admin_dashboard_page.dart | جزئي — subscription creation only |
| AdminTools.kt | admin overview, monitoring, audit-log viewer, notifications and settings | جزئي — developer photo upload and QR storage remain outstanding |
| AppLock.kt | security/app_lock.dart; secure local PIN, lifecycle gate and optional biometric unlock | جزئي — CI tests/build checks exist; real-device biometrics/lifecycle still pending |
| AuthScreen.kt | features/auth | جزئي — registration/login exists; full parity unverified |
| Booking.kt | patient appointment_booking_page.dart; server appointments.js | جزئي |
| Booking2.kt | patient appointment booking | جزئي — compare alternate booking rules |
| ClinicBranches.kt | doctor_branches_page.dart; doctor routes | جزئي |
| DevCard.kt | admin developer name, biography and HTTPS photo URL settings | جزئي — no S3 image upload or public developer card verified |
| DoctorAnalytics.kt | doctor_analytics_page.dart; doctor analytics API | جزئي |
| DoctorHome.kt | doctor_dashboard_page.dart | جزئي |
| DoctorProfileUi.kt | doctor_profile_page.dart; doctor routes | جزئي |
| DoctorSearchUi.kt | patient patient_pages.dart / DoctorsPage | جزئي |
| DoctorSharedHealthProfile.kt | doctor_patient_files_page.dart; medical-files routes | جزئي — sharing/consent audit required |
| DoctorWorkplaceGeofencing.kt | foreground geofence monitor using configured workplace radii and central presence API | جزئي — Android/iOS background geofencing and reboot restoration remain outstanding |
| DoctorWorkplacePermissionGate.kt | foreground location permission prompt is wired from doctor dashboard only when workplaces exist | جزئي — background permission lifecycle and device behavior remain unverified |
| Doctors.kt | patient patient_pages.dart; doctor API | جزئي |
| Emergency.kt | patient emergency_page.dart | جزئي — emergency contacts/actions need parity test |
| FamilyProfiles.kt | patient family_health_profile_page.dart | جزئي |
| Home.kt | main.dart / patient dashboard | جزئي |
| MainActivity.kt | Flutter Android runner generated in workflow | جزئي — Android build exists; iOS runner generated in CI only |
| MedicationPlans.kt | patient family_medication_page.dart; multi-time schedules, dose text, optional end date and central API persistence | جزئي — family/medication lifecycle and device reminders need further verification |
| MedicationReminderScheduler.kt | local notification service with multi-time daily reminders, taken/snooze actions and dose log | جزئي — end-date cancellation after prolonged inactivity, reboot, DST and device tests remain |
| Messages.kt | communication_pages.dart; communication API | جزئي |
| MessagesUi.kt | ConversationListPage / ConversationPage | جزئي |
| MyAppointmentsUi.kt | PatientAppointmentsPage | جزئي |
| NotificationPermission.kt | notification dependencies and workflow permissions | جزئي — permission lifecycle/device tests pending |
| Notifs.kt | NotificationsPage; communication API | جزئي |
| Onboarding.kt | auth/onboarding flow | جزئي — full parity unverified |
| PatientFavorites.kt | FavoritesPage; patient APIs | جزئي |
| PatientHealthProfile.kt | PatientHealthPage / PatientProfilePage | جزئي |
| PatientHome.kt | patient home/services navigation | جزئي |
| PatientPrescriptions.kt | PatientPrescriptionsPage; doctor prescription API | جزئي — patient-side hiding is implemented; device/API CI verification pending |
| PatientServicesHub.kt | patient_services_page.dart | جزئي |
| PatientVisitPreparation.kt | visit_preparation_page.dart | جزئي |
| PatientVisitSummary.kt | visit_summary_page.dart | جزئي |
| PatientsUi.kt | patient_pages.dart | جزئي |
| Photo.kt | medical_files_page.dart / file_picker | جزئي — photo capture/upload parity unverified |
| Prescriptions.kt | patient prescriptions / doctor clinical actions | جزئي |
| Privacy.kt | privacy information page and authenticated account deletion/anonymization flow | جزئي — granular consent, export, retention policy review and storage-backed deletion tests remain |
| PushNotifications.kt | central notification rows and device-token endpoints exist; Flutter background provider delivery is not implemented | ناقص — no verified FCM/APNs delivery without introducing a push provider |
| QueueBooking.kt | patient queue status + doctor queue APIs/UI | جزئي |
| Renewal.kt | doctor renewal requests, admin confirm/reject, subscription/payment records and Flutter pages | جزئي — full payment-provider verification and broader concurrency/device tests remain |
| SehatiTheme.kt | main.dart theme | جزئي — specialty page now has the requested light-purple visual structure; app-wide theme parity remains |
| Settings.kt | patient/doctor profile settings, app lock, privacy, developer and payment settings | جزئي — photo upload and remaining legacy preferences need parity review |
| SpecIcons.kt | specialty_catalog.dart + original sp_*.png restored in build | جزئي — generated 12-icon 3D PNG set exists in the working session but is not yet committed as app assets; app currently uses restored original sp_*.png files |
| Specialties.kt | specialty_catalog.dart contains 83 entries | جزئي — 83-item catalog, ordered featured specialties, Arabic-normalized search, live appointment-backed popular filter, location-backed nearby filter, pediatric filter, unread badge, horizontal 3-column cards and five-tab navigation are implemented; CI/device verification pending |
| ToothIcon.kt | specialty asset/fallback icon | جزئي |
| UiRefresh.kt | refresh patterns in pages | جزئي — full refresh lifecycle unverified |
| Validate.kt | scattered form validation | جزئي — centralized parity unverified |
| WorkDays.kt | doctor profile/branch workdays | جزئي — full schedule and availability flow unverified |

## High-priority gaps confirmed from current Flutter/server source

1. **Specialty discovery UI:** current source contains the 83-item catalog, Arabic-normalized search, live popular/nearby filters, pediatric filter, unread badge, horizontal 3-column cards and five-tab navigation. Exact pixel parity with the supplied reference image still needs device/screenshot verification.
2. **Specialty assets:** build restores original `sp_*.png` files from Kotlin and `icons.zip`; the requested 12 new 3D transparent PNG illustrations are not present as dedicated generated assets.
3. **Doctor/clinic:** weekly schedule, availability enforcement, path-only logo reference, branch working hours, booking accept/reject, analytics and workplace configuration are implemented. Foreground workplace entry/exit is wired; background geofencing, device permission behavior and real image storage remain incomplete.
4. **Patient:** Flutter counterparts exist for family profiles, health, prescriptions, medication, emergency, files, visit preparation/summary, favorites, notifications, conversations and appointments. Medication supports multiple times/end dates and central persistence; account deletion anonymizes identity while retaining clinical/financial records. Other CRUD, sharing and authorization flows remain partially verified.
5. **Notifications/audio:** booking notification rows and foreground sound cues exist; medication local notifications support daily times and action buttons. Background FCM/APNs delivery and custom event-specific sounds remain incomplete.
6. **Admin/developer:** dashboard includes overview/stats, account search by name/email/phone/ID, doctor approval, subscription grant/cancel/history, renewal decisions, settings, monitoring, audit logs and account notifications. Developer name/bio/manual HTTPS image URL are editable; S3 photo upload and QR upload remain deferred.
7. **Backend:** PostgreSQL migrations 001–016 have passed the CI integration workflow, including doctor workplaces, medication end dates and account deletion. Deployment to Sham Cloud has not been run or verified. S3-backed files, push delivery, production security and operational review remain.
8. **iOS:** Flutter iOS foundation check passed on commit 462c6f5. No signed IPA/TestFlight installation is evidenced; native background location/push and real-device validation remain pending.
9. **Upgrade compatibility:** Android workflow preserves `applicationId=com.sehati.app`, restores the fixed signing key from the existing secrets, sets `versionCode=GITHUB_RUN_NUMBER`, and now sets the installed display name to `طريق صحتي`. Final signature continuity and APK installation over the old app must still be verified from the successful release artifact/device install.

## Build evidence boundary

Admin migration validation and Flutter iOS foundation passed on commit `462c6f550f677da0ab65234d42b52bff9bc88f61`; Android build/release checks are being rerun after fixing plugin compileSdk workflow setup. No APK installation over the existing app is verified. Only a completed run and artifact tied to the final branch head can certify the final APK.

## Admin/developer migration update (2026-12-19)

Scope: Kotlin sources `Admin.kt`, `AdminPlus.kt`, `AdminPayment.kt`, `AdminTools.kt`, `DevCard.kt`, and `Renewal.kt`, compared with the centralized PostgreSQL/Express API and Flutter implementation on `migration/ios-flutter-bootstrap`.

| Capability | Current implementation | Status / verification |
|---|---|---|
| Admin authorization | `requireAuth` + `requireRole('admin')` applied to all `/admin/*` routes in the admin router | Implemented in source; 403 integration tests for patient/doctor not yet run |
| Existing doctor list/approval | Preserved and audited | Existing behavior retained; not re-tested in this change |
| Admin overview/stats | Counts patients, doctors, clinics, appointments, today's appointments and role distribution | Implemented in API source; DB execution not yet verified |
| Account search | Searches full name or exact account UUID; returns doctor approval and latest subscription metadata | Implemented in API and Flutter source; UI runtime not yet verified |
| Cash subscription grant | Accepts months/paymentMethod=cash while retaining planName/amount/currency compatibility; inserts subscription, payment and audit in one transaction | Implemented in API source; transaction failure tests not yet run |
| Subscription cancellation | Changes subscription status to cancelled; does not delete user/account data | Implemented in API source; persistence test not yet run |
| Subscription history | Reads subscription, payment and latest audit actor details | Implemented in API source; DB execution not yet verified |
| Renewal requests | Doctor-owned POST/GET; admin list/confirm/reject; confirmation writes subscription, payment, request decision, audit and doctor notification in one DB transaction | Implemented in API source; rollback and concurrency tests not yet run |
| Duplicate pending renewal | Partial unique index allows at most one pending request per doctor | Added in migration 012; migration not yet applied |
| Contact/payment settings | Admin GET/PUT; doctor read-only GET; text settings stored in app_settings JSONB | Implemented in API and Flutter source; end-to-end verification pending |
| Monitoring | Returns database connectivity and user counts only; no message or prescription content selected | Implemented in API source; response contract test not yet run |
| Audit log API | Paginated GET endpoint | Implemented in API source; Flutter audit-log viewer not implemented |
| New-user admin notification | Registration transaction inserts a notification for every admin for each new patient/doctor | Implemented in auth source; registration integration test not yet run |
| Flutter admin center | Four tabs: overview, accounts, subscriptions, monitoring; renewal and settings screens linked from menu | Source added; flutter analyze/test and device interaction not yet verified |
| Doctor renewal UI | Contact actions, WhatsApp, copy Sham Cash code, duration, declared amount and request history | Source added; device interaction not yet verified |
| Developer profile image | No upload flow implemented; S3-backed storage is not configured/verified | Not migrated |
| QR image upload | Deliberately deferred until server-side S3 storage is configured | Deferred by scope |
| Developer audit/history UI | API exists for audit logs, but no dedicated Flutter viewer | Partial |

### Migration 012

`database/migrations/012_admin_renewals_settings.sql` creates `sehati.renewal_requests` and `sehati.app_settings`, including the partial unique index for one pending renewal per doctor. It has been applied successfully in the PostgreSQL CI integration workflow; no production database migration has been run.

### Test evidence boundary

No claim is made that `flutter analyze`, `flutter test`, server syntax checks, database migrations, 403 role tests, transaction rollback tests, cancellation retention tests, monitoring privacy tests, or audit coverage tests have passed. GitHub Actions runs were observed starting for the Flutter changes; final conclusions must be based on their completed results. No deployment was performed.

### Follow-up CI observation

A GitHub Actions run against Flutter commit `64cff3dc0cb6f33854429700df886a2f21da3a15` completed its Android analyze step with one fatal analyzer error: duplicate declaration of `ApiClient.put` at `lib/core/api/api_client.dart:23`. The duplicate declaration was removed in commit `2e8efbd9545edc9475565c1dbb6b2e579a2e6378`. The earlier run's widget tests and APK build were skipped because analysis failed. This correction has **not yet been verified by a completed run on the corrected branch head**. A dedicated validation workflow was added in commit `45cb7e2ab437e959868fe402f779f7714a27e94b`; no status checks were returned for that commit at audit time.


## Doctor and clinic migration batch 1 (2026-12-19)

Scope: `DoctorHome.kt`, `DoctorProfileUi.kt`, `WorkDays.kt`, `ClinicBranches.kt`, `Booking.kt`, and `Booking2.kt`, compared against the Flutter doctor/clinic pages and PostgreSQL API.

| Capability | Implementation in this batch | Evidence / boundary |
|---|---|---|
| Doctor logo | `doctor_profiles.logo_path` stores a validated account-scoped relative storage key; profile API and Flutter profile editor read/write the path | Migration 013 and PostgreSQL CI round-trip. No upload endpoint or file bytes are created; actual image storage/display waits for storage configuration |
| Global weekly schedule | Doctor profile retains days 1–7, start/end hours, slot duration and daily capacity | Existing doctor profile API query/update is exercised against PostgreSQL 16 by CI |
| Branch schedules | Each branch's `working_hours` JSON stores enabled weekdays, hours, slot duration and capacity; API validates shape/ranges; Flutter can create and edit the schedule | CI creates, updates and reads a branch schedule through authenticated HTTP routes |
| Availability | `is_available` is persisted separately from approval/subscription state and enforced by appointment creation | CI disables availability and asserts booking is rejected, then re-enables it |
| Booking-created cue | Patient receives a persisted notification with `soundKey=booking_created`; Flutter plays a short system-sound cue after successful booking | Foreground Flutter behavior; not a background push guarantee |
| Booking-accepted cue | Patient notification receives `soundKey=booking_accepted`; Flutter plays a distinct system-sound sequence when an unread acceptance notification is opened | Foreground notification-view behavior |
| New doctor request cue | Doctor receives `soundKey=doctor_new_booking_request`; Flutter dashboard polls pending requests and plays a distinct sequence when a new request appears | Foreground dashboard polling (25-second interval); no background delivery claim |
| CI coverage | PostgreSQL 16 workflow applies migrations through 013 and tests profile/logo parameters, branch schedule insert/update/read, availability rejection, booking creation, acceptance and notification sound keys | Run must be green on the exact commit before this batch is CI-verified |

Actual FCM/APNs background push delivery and configured custom audio files remain unverified. The three cues in this batch use platform system sounds, not uploaded audio assets. No deployment was performed.


### Batch 1 CI result (verified)

- Code correction commit: `27ff2d18df1f567642bd72610152500353db9029`.
- Admin migration validation run **#11**: **SUCCESS** — PostgreSQL 16 integration and Flutter checks both passed. The run applied migrations 001–013, passed Node syntax checks, exercised doctor profile/logo path parameters, branch schedule create/update/read, availability rejection, booking creation/acceptance and all three notification sound keys; `flutter analyze` and `flutter test` also passed.
- [Admin migration validation run #11](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50487915680).
- Additional checks on the same correction commit: [API checks #124](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50487915738) and [API container check #34](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50487915748) both completed successfully.
- The preceding run #10 failed only at the JavaScript syntax check because the URL-matching regular expression had invalid delimiters; commit `27ff2d18` replaced it with explicit URL-prefix checks. The corrected commit is the one verified by run #11.


## App lock migration batch (2026-12-19)

- Added Flutter local app-lock implementation backed by `flutter_secure_storage`; PIN hashes use PBKDF2-HMAC-SHA256 with a random per-PIN salt and constant-time digest comparison.
- Added enable/change/disable flows, PIN validation (4–32 characters), failed-attempt tracking with five-attempt lockout state, and an app lifecycle gate for authenticated patient/doctor/admin sessions.
- Added settings controls to patient and doctor profiles. Biometric unlock is implemented with PIN fallback; CI Flutter tests pass on commit 462c6f5. Android/iOS device lifecycle and biometric prompts remain pending. The app-lock secret remains local and is not sent to the server.


## Privacy and app-lock follow-up (2026-12-19)

- Added a Flutter privacy information page and linked it from the patient profile. Its wording deliberately avoids unverified claims about hosting region, retention periods, completed deletion, or Firebase storage.
- Added the app-lock settings card to the patient profile (the initial wiring was missing and is corrected in this batch).
- Privacy screen remains informational, but an authenticated account deletion/anonymization endpoint and patient/doctor UI controls have since been added. Granular consent, data export, retention schedule and a legally reviewed published policy remain unimplemented.
- App lock now supports opt-in fingerprint/face authentication through local_auth with PIN fallback. Real-device biometric prompts and lifecycle behavior remain to be verified.


## Doctor workplace data/API migration batch (2026-12-19)

- Added PostgreSQL migration 014 for doctor-owned clinic/hospital workplace coordinates, configurable radius (50–1000m), enablement, and current presence state.
- Added authenticated doctor-only API to list/upsert/delete workplace types and record presence transitions while rejecting workplace IDs not owned by the doctor.
- Added PostgreSQL 16 HTTP integration assertions for create/read, enter/exit state, and invalid coordinate rejection.
- Flutter profile links to a dedicated workplace configuration page. The doctor dashboard can request foreground location permission and detect entry/exit against saved radii while the dashboard is active; only presence transitions (not raw coordinates or route history) are sent to the API.
- Background geofence monitoring, Android boot re-registration, iOS background execution, and real-device permission behavior remain outstanding and are not claimed.


## Admin tools migration batch (2026-12-19)

- Added Flutter admin audit-log viewer backed by authenticated `GET /api/v1/admin/audit-logs`, with 50-row pagination, refresh, expandable metadata, and operation timestamps.
- Added direct admin access to the existing account notifications screen.
- Added PostgreSQL HTTP integration coverage proving the audit endpoint returns the recorded doctor-approval action.
- Developer image upload remains deferred because the server storage provider is not configured; no Firebase image write was carried forward.


## Admin payment information follow-up (2026-12-19)

- Migrated the legacy payment instruction note into centralized `app_settings` as `contact_notes`, exposed to doctors through the authenticated settings read route, and displayed it on the Flutter renewal page.
- Admin settings now load/edit/save the note with the Sham Cash code and subscription price text.
- Added PostgreSQL 16 HTTP integration coverage for admin save and doctor read.
- QR image upload/display remains deferred until a real server-side storage service is configured; the old Firestore base64 image path was not copied into the central database.


## Biometric app-lock migration batch (2026-12-19)

- Added cross-platform biometric unlock through the Flutter `local_auth` plugin, covering enrolled biometrics supported by the device (fingerprint/face as exposed by the OS).
- Biometric unlock is opt-in, requires successful biometric verification before enabling, and always retains PIN fallback. The preference is stored locally in secure storage and cleared when app lock is disabled.
- Added Android biometric permission and configured generated Android runners to use `FlutterFragmentActivity`; iOS CI runner receives the Face ID usage description.
- Added tests for five-attempt lockout and local biometric preference cleanup. Real-device Android/iOS biometric prompts and lifecycle behavior remain pending; CI build/test is not a substitute for device validation.


## Admin statistics parity follow-up (2026-12-19)

- Added the professional-profile count to both admin overview and stats API responses, and exposed it as a metric in the Flutter admin dashboard.
- Added PostgreSQL HTTP integration coverage asserting that the approved CI doctor is counted in both professional profiles and clinics.


## Medication reminder parity follow-up (2026-12-19)

- Expanded local reminder plans to support multiple daily times, dose text, optional end date, action buttons for “taken” and 10-minute snooze, and a local dose-action log (last 100 actions). Added unit tests for multi-time parsing, invalid values and end-date detection.
- Restored saved local reminders with their stored dose, time list and end date; expired plans are not re-armed during restore.
- Platform daily repeating notifications are managed by the OS. End-date cancellation is enforced when the app restores/synchronizes plans and when a reminder action is handled; if the app remains unopened beyond the end date, the OS may still show a repeating reminder until the next app sync. Device reboot, DST/time-zone changes, notification permission and action handling require real-device verification.
- The account API stores the multi-time schedule as a comma-separated time label; no medication dosage recommendation is generated by the app.


## Medication plan server synchronization follow-up (2026-12-19)

- Added PostgreSQL migration 015 with an optional medication-plan end date.
- Central API now validates and stores up to four distinct daily times in the existing time label, returns the end date, and rejects malformed time/date values.
- Flutter synchronizes the optional end date and multiple times with the central API; PostgreSQL HTTP integration tests create/read the multi-time plan and reject invalid times.
- This does not change a prescription or recommend a dose; the patient enters the schedule provided by their clinician.


## Account deletion and anonymization batch (2026-12-19)

- Added authenticated DELETE /api/v1/auth/me requiring current-password reauthentication. Admin accounts are protected from self-deletion.
- The transaction removes account profiles, family/health/medication data, favorites, notifications, device tokens, refresh/reset/verification credentials, conversations and medical-file metadata. When medical objects exist, storage must be configured and every object deletion must succeed before the account transaction can complete.
- The user row becomes an inactive tombstone with null email/phone, replacement password hash and deleted_at; existing JWT access tokens are rejected by the active-account check.
- Appointment identity snapshots are anonymized. Prescription/visit-summary and financial history are retained against the tombstone for continuity; active doctor subscriptions are cancelled and pending renewals rejected.
- Added PostgreSQL HTTP integration coverage for patient deletion, token invalidation and anonymization. Real storage-backed deletion and doctor-account deletion still require integration tests with an actual S3-compatible test bucket; no live storage credentials were read or changed.


## Admin account search and overview parity (2026-12-19)

- Added the total account count to the admin overview and dashboard, alongside the existing patient, doctor, clinic, professional-profile and appointment metrics.
- Expanded admin account search to match email and phone as well as name and exact account ID; added an authenticated API integration assertion for email search.


## Developer settings parity follow-up (2026-12-19)

- Added editable developer biography alongside the developer name and optional HTTPS image URL in the admin settings API and Flutter form.
- The API rejects non-HTTPS developer image URLs. S3 image upload is still not implemented because no configured storage service has been verified; QR upload remains deferred.
- Admin account search now matches email and phone as well as name and exact account ID, and the dashboard includes total account count.
