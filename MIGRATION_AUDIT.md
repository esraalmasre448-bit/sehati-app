# MIGRATION_AUDIT — Kotlin to Flutter

Baseline checked: Kotlin reference under `app/` against the shared Flutter client under `flutter_app/`, both on `main`.
Audit rule: a Flutter screen or route is marked **جزئي** unless its complete user flow, persistence, authorization, error handling and platform behavior are verified. File-name similarity alone is not feature parity.

## Kotlin source inventory (53 files)

| Kotlin source | Flutter counterpart / evidence | Status |
|---|---|---|
| Account.kt | auth/account flows | جزئي — audit individual profile/settings flows |
| Admin.kt | admin dashboard, account search, approval, subscriptions, renewals, audit logs, settings and monitoring | جزئي — major admin workflows are implemented and CI-tested; some operational/storage tools remain |
| AdminPayment.kt | admin settings, contact/payment instructions, cash subscription grant, payment history and S3 QR upload/preview | جزئي — upload pipeline and doctor preview exist; live bucket operations await S3 configuration |
| AdminPlus.kt | admin dashboard cash subscription grant, cancellation, renewal and history flows | جزئي — payment-provider verification and remaining edge cases need testing |
| AdminTools.kt | admin overview, monitoring, audit-log viewer, notifications, settings and S3 asset upload controls | جزئي — live S3 bucket operations remain unverified; all active AdminTools screens have Flutter/API counterparts |
| AppLock.kt | security/app_lock.dart; secure local PIN, PBKDF2 salted hash, five-attempt lockout, optional biometric unlock, lifecycle relock, forgot-PIN logout and fail-closed storage error handling | منقول بالكود واختبارات Flutter ناجحة؛ Android analyze + widget tests + release APK build + artifact upload نجحت على `3f39af74415b2360b7f121bbc3c37f1fa598bf72` (run `50515124251`). iOS foundation analyze + widget tests + unsigned build نجحت على `1aa4322e362969059e2207f8d3fa09b026a65962` (run `50513592905`) حيث كان كود AppLock موجوداً. اختبار البصمة/Face ID على أجهزة فعلية غير منفذ |
| AuthScreen.kt | features/auth/auth_page.dart + AuthRepository + authenticated API | جزئي — patient registration/login, email-code verification and password reset are wired; legacy confirmation-password validation, optional international phone validation and senior-accessibility mode are restored with Flutter widget tests. SMTP email delivery and physical-device accessibility review remain external verification items |
| Booking.kt | patient/appointment_booking_page.dart + authenticated PostgreSQL appointments API | جزئي — Flutter submits authenticated bookings with branch, family-member, visit-type and note fields; server validates doctor approval/subscription/availability, branch schedule and capacity, duplicate requests, and allocates a pending queue number/time. The legacy direct Firestore slot-write path is intentionally not reused. Widget coverage added for booking payload and unavailable branch days; live queue estimate remains in the queue-status feature and physical-device review is pending |
| Booking2.kt | patient appointment booking | جزئي — compare alternate booking rules |
| ClinicBranches.kt | doctor_branches_page.dart; doctor routes | جزئي |
| DevCard.kt | DevCard composable declaration; no call site found in the Kotlin app. Active developer name/photo editing is in DevSettingsScreen and is moved to Flutter admin settings/S3 assets | غير مستخدم كشاشة فعلية في النسخة القديمة؛ لا توجد بطاقة عامة نشطة مثبتة لنقلها |
| DoctorAnalytics.kt | doctor_analytics_page.dart; doctor analytics API | جزئي |
| DoctorHome.kt | doctor_dashboard_page.dart | جزئي |
| DoctorProfileUi.kt | doctor_profile_page.dart; doctor routes | جزئي — Flutter now edits the doctor display name and profile photo, with API validation and public directory photo exposure; reusable avatars display the photo on patient home, directory, details, emergency and favorites. PostgreSQL/API, Flutter analyze and widget tests passed on commit `422218b642a3c47241b77e3e600dd2bc028b8927` (run `52014563933`); Android Java/Kotlin source compilation and device review remain open |
| DoctorSearchUi.kt | patient patient_pages.dart / DoctorsPage | جزئي |
| DoctorSharedHealthProfile.kt | medical-files routes and patient/doctor file pages | جزئي — explicit 30-day share, revoke, active subscription/appointment checks and family-member matching are implemented; S3 download needs storage |
| DoctorWorkplaceGeofencing.kt | Kotlin Android geofences for clinic/hospital with ENTER/EXIT transitions, persisted doctor UID, receiver and BOOT_COMPLETED re-registration; Flutter counterpart currently monitors only while foreground and resets OFFSITE on pause/stop/logout | جزئي — legacy Kotlin boot restoration is implemented; Flutter background geofencing/permission flow is not yet migrated or device-verified |
| DoctorWorkplacePermissionGate.kt | foreground location permission prompt is wired from doctor dashboard only when workplaces exist | جزئي — background permission lifecycle and device behavior remain unverified |
| Doctors.kt | patient patient_pages.dart; doctor API | جزئي |
| Emergency.kt | patient emergency_page.dart; `/api/v1/emergency/doctors` | جزئي — active approved subscribed emergency doctors are filtered server-side; integration check added |
| FamilyProfiles.kt | family list with owner-scoped add/edit/delete and central health profile | جزئي — edit/authorization and linked medical-file CI checks added |
| Home.kt | main.dart / patient dashboard | جزئي |
| MainActivity.kt | Flutter Android/iOS runners generated by CI workflows | جزئي — iOS foundation check passed; signed Android release and device upgrade verification pending |
| MedicationPlans.kt | patient family_medication_page.dart; multi-time schedules, dose text, optional end date and central API persistence | جزئي — family/medication lifecycle and device reminders need further verification |
| MedicationReminderScheduler.kt | Native Android AlarmManager one-shot alarms per dose, end-date-bounded re-arming, boot/date/time/timezone-offset restoration, foreground looping alarm audio, lock-screen alarm Activity, taken/snooze actions, local dose log and migration of legacy Kotlin schedules/history; Flutter method-channel bridge | CI verified on source commit 8de57a9: Flutter analyze, widget/contract tests, Android Java/Kotlin compilation and all companion workflows passed without APK packaging; exact-alarm/notification/full-screen permissions and OEM/device behavior still require physical-device validation |
| Messages.kt | communication_pages.dart; communication API | جزئي |
| MessagesUi.kt | ConversationListPage / ConversationPage | جزئي |
| MyAppointmentsUi.kt | PatientAppointmentsPage | جزئي |
| NotificationPermission.kt | notification dependencies and workflow permissions | جزئي — permission lifecycle/device tests pending |
| Notifs.kt | NotificationsPage + session-wide authenticated PostgreSQL/SSE event hub shared across patient, doctor and admin screens; Android UnifiedPush background path | جزئي — foreground live delivery is CI-tested; Android background delivery is implemented but gated on VAPID host secrets and distributor/device validation; iOS background push is unsupported |
| Onboarding.kt | features/onboarding/first_run_guide.dart; account-specific first-run patient/doctor/clinic guide with skip/next/finish and local seen-state persistence | Implemented in Flutter source; widget/CI verification pending |
| PatientFavorites.kt | FavoritesPage; PostgreSQL-backed list/add/remove endpoints | جزئي — owner-scoped and integration-tested; favorites limited to active approved doctors |
| PatientHealthProfile.kt | PatientHealthPage / PatientProfilePage | جزئي |
| PatientHome.kt | `flutter_app/lib/main.dart`, `patient_home_doctors.dart`, `DoctorsPage`, `DoctorDetailPage` | جزئي — eight specialty shortcuts, API-backed doctor cards/details, inline home search, opt-in distance sorting, queue and clinic-directions shortcuts are implemented; remaining differences are documented below |
| PatientPrescriptions.kt | PatientPrescriptionsPage; doctor prescription API | منقول بالكود ومختبر آلياً: عرض الوصفات وطلبات التحاليل وإخفاء المريض لمستنده دون حذف نسخة الطبيب؛ اختبار الجهاز مؤجل للمرحلة النهائية |
| PatientServicesHub.kt | patient_services_page.dart | جزئي |
| PatientVisitPreparation.kt | visit_preparation_page.dart | جزئي |
| PatientVisitSummary.kt | visit_summary_page.dart; account-scoped encrypted local draft restore/autosave/clear | جزئي — local secure-storage behavior still needs physical-device verification |
| PatientsUi.kt | patient_pages.dart | جزئي |
| Photo.kt | medical_files_page.dart / file_picker | جزئي — image/document selection and family ownership exist; camera capture and S3 upload/download need device/storage verification |
| Prescriptions.kt | patient prescriptions / doctor clinical actions | منقول بالكود ومختبر آلياً: وصفات دوائية وطلبات تحاليل مرتبطة بموعد مؤكد/مكتمل، مع إشعار ذري وإخفاء مستقل لكل طرف؛ الإملاء العربي يحتاج اختبار الميكروفون على الجهاز في المرحلة النهائية |
| Privacy.kt | privacy information page and authenticated account deletion/anonymization flow | جزئي — granular consent, export, retention policy review and storage-backed deletion tests remain |
| PushNotifications.kt | central PostgreSQL notifications + authenticated SSE foreground stream + encrypted Web Push delivery through UnifiedPush subscriptions | جزئي — Android opt-in, per-installation registration and background handler are implemented; API fails closed with HTTP 503 until VAPID host secrets are configured; distributor/device validation remains; iOS background push is unsupported |
| QueueBooking.kt | patient queue status + doctor queue APIs/UI | جزئي |
| Renewal.kt | doctor renewal requests, admin confirm/reject, subscription/payment records and Flutter pages | جزئي — full payment-provider verification and broader concurrency/device tests remain |
| SehatiTheme.kt | main.dart theme | جزئي — specialty page now has the requested light-purple visual structure; app-wide theme parity remains |
| Settings.kt | patient/doctor profile settings, app lock, privacy, developer and payment settings | جزئي — photo upload and remaining legacy preferences need parity review |
| SpecIcons.kt | specialty_catalog.dart + original sp_*.png restored in build | جزئي — generated 12-icon 3D PNG set exists in the working session but is not yet committed as app assets; app currently uses restored original sp_*.png files |
| Specialties.kt | specialty_catalog.dart contains the 83-entry catalog copied from Kotlin | منقول بالكود؛ Flutter analyze/widget suite passed on `fd9d166f9ba66dcfa0c0b0f87e5d7448cbd1ad87` (run `50535016259`). No dedicated specialty regression test or physical-device screenshot/pixel-parity verification is evidenced; exact visual parity remains unverified |
| ToothIcon.kt | specialty asset/fallback icon | جزئي |
| UiRefresh.kt | refresh patterns in pages | جزئي — full refresh lifecycle unverified |
| Validate.kt | scattered form validation | جزئي — centralized parity unverified |
| WorkDays.kt | doctor profile workdays + patient booking date filtering; branch-specific schedules | جزئي — global doctor weekday parity is implemented and CI-tested; branch-specific schedule/availability still needs verification |

## High-priority gaps confirmed from current Flutter/server source

1. **Specialty discovery UI:** current source contains the 83-item catalog, Arabic-normalized search, live popular/nearby filters, pediatric filter, unread badge, horizontal 3-column cards and five-tab navigation. The patient-home search now passes its entered query into the existing doctor directory; exact pixel parity with the supplied reference image still needs device/screenshot verification.
2. **Specialty assets:** build restores original `sp_*.png` files from Kotlin and `icons.zip`; the requested 12 new 3D transparent PNG illustrations are not present as dedicated generated assets.
3. **Doctor/clinic:** weekly schedule, availability enforcement, path-only logo reference, branch working hours, booking accept/reject, analytics and workplace configuration are implemented. Foreground workplace entry/exit is wired; background geofencing, device permission behavior and real image storage remain incomplete.
4. **Patient:** Flutter counterparts exist for family profiles, health, prescriptions, medication, emergency, files, visit preparation/summary, favorites, notifications, conversations and appointments. Medication supports multiple times/end dates and central persistence; account deletion anonymizes identity while retaining clinical/financial records. Other CRUD, sharing and authorization flows remain partially verified.
5. **Notifications/audio:** booking notification rows and foreground sound cues exist. Flutter now maintains one authenticated SSE connection across every unlocked app role and displays incoming notifications outside the NotificationsPage. Medication reminders have been moved from repeating Flutter notifications to native Android exact one-shot alarms per dose. The native receiver checks the saved treatment end date before re-arming the next dose and restores schedules after boot, clock/date changes and timezone changes. A foreground `systemExempted` audio service loops the alarm tone until the taken/snooze action, with a lock-screen Activity and a notification fallback. Flutter reads the native dose log; the schedule and alert path has no network dependency. CI compilation and contract tests passed on source commit `8de57a9a401ae4aae5293fc2a191ba5776920c78`; Android exact-alarm, full-screen-intent and foreground-service permissions plus OEM behavior still require device validation. UnifiedPush background transport is implemented in the Flutter source and API: authenticated per-user endpoint registration, encrypted Web Push dispatch from PostgreSQL notification events, stale-subscription cleanup, HTTPS/public-DNS endpoint validation, VAPID configuration reporting, and generic lock-screen alerts that fetch notification details through the authenticated API. Delivery remains disabled until the API host is configured with private VAPID subject/public/private keys; Android requires a compatible distributor such as ntfy installed and selected. Physical-device/background/force-stop/OEM validation remains deferred to the final phone test, and the official connector currently targets Android/Linux rather than iOS. The existing SSE stream remains the foreground path; no Firebase/FCM is used.
6. **Admin/developer:** dashboard includes overview/stats, account search by name/email/phone/ID, doctor approval, subscription grant/cancel/history, renewal decisions, settings, monitoring, audit logs and account notifications. Developer name/bio/manual HTTPS image URL and S3 asset upload controls exist; actual upload/replace/delete requires configured storage.
7. **Backend:** the current branch contains migrations `001`–`016`, `018`–`022` (migration `017` is absent; numbering has not been renumbered). The latest PostgreSQL 16 workflow applied all present migrations successfully on commit `fd9d166f9ba66dcfa0c0b0f87e5d7448cbd1ad87` (run `50535016259`). Production deployment remains unrun. S3-backed files, push delivery, production security and operational review remain.
8. **iOS:** Flutter iOS foundation check passed on commit 462c6f5. No signed IPA/TestFlight installation is evidenced; native background location/push and real-device validation remain pending.
9. **Upgrade compatibility:** Android workflow preserves `applicationId=com.sehati.app`, restores the fixed signing key from the existing secrets, sets `versionCode=GITHUB_RUN_NUMBER`, and now sets the installed display name to `طريق صحتي`. Final signature continuity and APK installation over the old app must still be verified from the successful release artifact/device install.

## Medication alarm implementation update (2026-12-23)

- Verified the declared dependency is `flutter_local_notifications: ^17.2.4`; the 17.2.4 changelog contains a macOS-only change. The Android medication expiry gap was in the app's use of a daily repeating schedule, not a plugin feature added in that release.
- Added `flutter_app/tool/android_native/MedicationAlarmScheduler.kt`. Android schedules each dose as an exact one-shot `AlarmManager` alarm, checks the current locally stored plan and end date at trigger time, and re-arms only if the next local calendar date is within the treatment period.
- The native scheduler restores alarms after reboot, app replacement, date changes, clock changes, timezone changes and timezone-offset changes (including DST offset transitions). It uses the system's current local timezone and does not call the network.
- Legacy schedules stored by the Kotlin app in `medication_local_reminders` are imported, including both the three-field legacy format and the active-plan format. Legacy dose history in `medication_dose_log` is also copied into the native local history store. When the API's plan ID becomes available, matching old `uid:planId` alarm aliases are cancelled to prevent duplicates.
- The patient medication page initializes notification/exact-alarm permissions and invokes native restoration before rebuilding local plans. Scheduling fails closed if Android 13+ notification permission or Android 12+ exact-alarm access is missing, so a hidden, non-actionable looping alarm is not started.
- Added a native Flutter method-channel bridge in both Android check/release runner-generation workflows. The generated runner includes the native scheduler, alarm receiver, boot/time receiver, lock-screen Activity and foreground alarm-audio service.
- The foreground audio service loops the system alarm tone until the user selects **تم تناول الجرعة** or **تأجيل 10 دقائق**. The notification remains ongoing and provides the same actions. The service uses Android's `systemExempted` foreground-service type for the exact-alarm continuation use case; this remains subject to Android permission and platform policy checks.
- Native taken/snooze actions are saved locally and exposed to Flutter's dose-history reader. The Flutter Android path no longer schedules a repeating medication notification through `zonedSchedule`; iOS retains the plugin-based local notification path.
- Added `flutter_app/test/medication_alarm_native_contract_test.dart` to check the native scheduler's one-shot, expiry, restore, action and looping-audio contract.
- **CI evidence:** workflow run `51298920810` completed successfully on source commit `8de57a9a401ae4aae5293fc2a191ba5776920c78`. Flutter analyze, Flutter widget/contract tests, and Android Java/Kotlin compilation all passed. All six workflows on the same commit (the Android check plus five companion workflows) completed successfully. The Android check compiled source only; no APK was built.
- **Evidence boundary:** no physical-device behavior is claimed as verified. Full-screen intent may be denied by Android 14+ policy or user settings; exact-alarm access and notification permission must be granted. Some OEM battery-management policies may still affect delivery. Final confirmation of ringtone behavior, lock-screen presentation, reboot, timezone changes and offline operation is reserved for the user's end-of-project phone test.

## Build evidence boundary

AppLock verification: Android analyze, widget tests, release APK build and artifact upload passed on branch head `3f39af74415b2360b7f121bbc3c37f1fa598bf72` (run `50515124251`). The iOS foundation check passed on `1aa4322e362969059e2207f8d3fa09b026a65962` while the AppLock source was present; this is not a claim of a current-head iOS build. No physical-device biometric test or APK installation over an existing app is verified.

## Admin/developer migration update (2026-12-19)

Scope: Kotlin sources `Admin.kt`, `AdminPlus.kt`, `AdminPayment.kt`, `AdminTools.kt`, `DevCard.kt`, and `Renewal.kt`, compared with the centralized PostgreSQL/Express API and Flutter implementation on `migration/ios-flutter-bootstrap`.

**Historical baseline snapshot:** this table records the initial admin review before the later batches documented below. Where it conflicts with later batch entries or the current source, the later evidence supersedes this snapshot.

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

**Historical baseline note (superseded by the dated batch evidence below):** at the time this initial snapshot was written, no completed validation evidence had yet been collected. Subsequent dated sections record the completed Flutter, PostgreSQL 16, authorization, transaction, monitoring, audit and Android build runs. No production deployment was performed.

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
| CI coverage | PostgreSQL 16 workflow applies migrations through 013 and tests profile/logo parameters, branch schedule create/update/read, availability rejection, booking creation, acceptance and notification sound keys | Verified on commit `27ff2d18df1f567642bd72610152500353db9029`, run [50487915680](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50487915680); Flutter analyze and tests passed in the same run |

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

- Added a Flutter privacy information page and linked it from the patient profile. The initial wording avoided unverified hosting/retention claims; account deletion/anonymization was implemented in a later batch documented below.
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
- Developer image upload now has an authenticated S3-compatible upload/verify/replace/delete pipeline and admin UI; real bucket operations remain unverified until storage is configured. No Firebase image write was carried forward.


## Admin payment information follow-up (2026-12-19)

- Migrated the legacy payment instruction note into centralized `app_settings` as `contact_notes`, exposed to doctors through the authenticated settings read route, and displayed it on the Flutter renewal page.
- Admin settings now load/edit/save the note with the Sham Cash code and subscription price text.
- Added PostgreSQL 16 HTTP integration coverage for admin save and doctor read.
- QR image upload/display now has an authenticated S3-compatible pipeline and signed doctor preview; it returns 503 when storage is not configured. The old Firestore base64 image path was not copied into the central database.


## Biometric app-lock migration batch (2026-12-19)

- Added cross-platform biometric unlock through the Flutter `local_auth` plugin, covering enrolled biometrics supported by the device (fingerprint/face as exposed by the OS).
- Biometric unlock is opt-in, requires successful biometric verification before enabling, and always retains PIN fallback. The preference is stored locally in secure storage and cleared when app lock is disabled.
- Added Android biometric permission and configured generated Android runners to use `FlutterFragmentActivity`; iOS CI runner receives the Face ID usage description.
- Added tests for five-attempt lockout and local biometric preference cleanup. Real-device Android/iOS biometric prompts and lifecycle behavior remain pending; CI build/test is not a substitute for device validation.


## Admin statistics parity follow-up (2026-12-19)

- Added the professional-profile count to both admin overview and stats API responses, and exposed it as a metric in the Flutter admin dashboard.
- Added migration 022 with a distinct doctor/clinic provider type; PostgreSQL HTTP integration verifies clinic registration, separate doctor/clinic counts and admin account labeling.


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
- The API rejects non-HTTPS developer image URLs. S3 image upload and QR upload/preview routes are implemented, but actual object-store upload/deletion remains unverified without configured S3.
- Admin account search now matches email and phone as well as name and exact account ID, and the dashboard includes total account count.


## Family medical-file ownership and sharing batch (2026-12-19)

- Medical-file upload now offers an explicit owner selection: the signed-in patient or one of their managed family members. File lists identify the family member owner.
- Eligible-doctor lookup and share creation now require a confirmed/completed appointment for the exact family member when a file belongs to a family member; the owner account's unrelated appointment is not enough.
- Doctor file listing and download re-check active share consent, expiry, approved doctor status, active subscription and the matching patient/family-member appointment. Patient revocation immediately removes list/download access.
- Added PostgreSQL HTTP integration coverage for patient-file sharing, doctor access, revocation, family file ownership and rejection of sharing without a matching family-member appointment. Actual file upload/download bytes remain dependent on configured S3-compatible storage.


## Family booking and health-profile parity follow-up (2026-12-19)

- Appointment booking now accepts an owned familyMemberId, validates ownership, stores it on the appointment and snapshots the family member name. Duplicate-booking checks distinguish the account holder from each managed family member.
- Flutter appointment booking loads the patient's family list and lets the patient choose themselves or a managed family member.
- Added PostgreSQL HTTP integration coverage for family health-profile create/read and a family-member appointment, which gates access to that family member's shared files.


## Doctor emergency availability migration batch (2026-12-19)

- Added doctor profile controls for opting into the emergency-doctor list and setting a dedicated emergency contact number, with validated persistence in the central profile_data JSONB field.
- The patient emergency list now reads the doctor-configured flag and emergency number from PostgreSQL; it still filters to approved doctors with active subscriptions. Existing map and dial actions remain in Flutter.
- Added PostgreSQL HTTP integration assertions for doctor emergency opt-in/contact, patient discovery and invalid phone rejection.


## Family profile management parity (2026-12-19)

- Added authenticated owner-scoped family member editing (name and relationship) to the central PostgreSQL API and Flutter family list. The edit endpoint rejects empty/oversized values and prevents doctors or other patients from modifying another account's family members.
- Added PostgreSQL-backed CI assertions for successful owner update and forbidden doctor update. Family member deletion remains owner-scoped; health profile and appointment linkage continue to use the same family member ID.


## Patient favorites central API (2026-12-19)

- Replaced the Flutter favorites data calls' previously missing server endpoints with PostgreSQL-backed list/add/remove routes. Only active, approved doctor accounts can be saved or returned; the patient can only modify their own list, duplicate additions are idempotent, and self-favoriting is rejected.
- Added migration 018 and CI integration assertions for list, add, persistence, remove and missing-item behavior.
- Fixed the family-member CI test ordering so the created member ID is captured before update and health-profile assertions.


## Visit summary privacy and draft persistence improvement (2026-12-19)

- Improved the pre-visit summary from an in-memory-only form to an account-scoped local encrypted draft using Flutter secure storage. Draft fields restore when the same account opens the page, are never automatically sent to the server, and can be explicitly cleared. Sharing remains a user-controlled review-and-copy action.


## Shared patient health profile consent migration (2026-12-19)

- Added PostgreSQL consent records for patient health profiles. Sharing is restricted to approved, actively subscribed doctors with a confirmed/completed appointment; consent expires after 30 days and can be revoked at any time.
- Added doctor-side authorization on every health-profile read. Revoked, expired, or otherwise ineligible access returns 403; profile fields are not exposed through the file-list endpoint.
- Added patient grant/revoke controls and a doctor-side consent-gated profile viewer. PostgreSQL CI now exercises grant, authorized read, revocation and denial after revocation.
- Device-level verification and any historical Firestore data migration are not included; no Firebase dependency was added to the new flow.


- Security follow-up: account deletion now removes health-profile consent records, and doctor-side reads also require the patient account to remain active. This prevents a stale consent row from surviving anonymization.


## Admin QR and developer image storage (2026-12-19)

- Added authenticated, expiring S3-compatible upload sessions for payment QR and developer profile images. Uploads are limited to JPEG/PNG/WEBP, with a 2 MiB QR limit and 5 MiB developer image limit; server verifies the uploaded object's MIME type and exact byte count before activation.
- The admin settings page can upload, preview, replace and delete both assets. Doctor renewal settings expose only a short-lived signed QR preview URL, never the underlying storage key.
- If S3 credentials/configuration are absent, upload returns HTTP 503 and does not report success. No secrets were read, created or changed. Real bucket upload, replacement and deletion remain unverified until S3-compatible storage is configured.


## Workplace presence lifecycle hardening (2026-12-19)

- The Flutter workplace monitor now stops its foreground location stream when the app is paused/detached and writes an authenticated `OFFSITE` presence update, preventing an old `AT_WORK` state from remaining indefinitely while location is no longer observed.
- On resume it reloads the doctor's configured workplaces and restarts monitoring only if location permission is already granted; it does not repeatedly prompt. A location-stream error also stops monitoring and attempts to clear presence.
- The doctor dashboard now awaits the `OFFSITE` update before performing an explicit logout.
- This remains **foreground-only** monitoring. It does not claim background geofencing, reboot restoration, or device-level location verification; those remain pending.


## App lock regression coverage (2026-12-19)

- Added Flutter regression coverage for PIN length policy, salted-hash-only storage, wrong/correct PIN handling, five-attempt lockout, reset behavior and local credential cleanup.
- Added a widget lifecycle test proving protected content stays hidden until unlock and the gate re-locks after the app is backgrounded.
- Biometric behavior, secure-storage behavior on physical Android/iOS devices, and lifecycle edge cases still require device verification.


## Additional completed migration batches (2026-12-19)

- Family member profiles now support owner-scoped edits in Flutter and PostgreSQL; doctors and other accounts cannot edit them.
- Patient favorites have central PostgreSQL list/add/remove routes with approved/active doctor filtering and duplicate-safe insertion.
- Patient health-profile sharing is explicit, expires after 30 days, and is revocable. Every doctor read rechecks consent, appointment, subscription, approval and patient account state; account deletion clears consent.
- Pre-visit summary drafts are saved per account in Flutter secure storage, restored locally and explicitly clearable; no automatic server upload occurs.
- Admin QR and developer-photo upload pipelines are implemented with short-lived signed URLs and object verification. S3 storage is not configured in CI, so actual bucket operations remain unverified.


### App lock completion update (2026-12-19)

- Flutter stores the PIN-derived PBKDF2-HMAC-SHA256 hash and random salt in platform secure storage; plaintext PIN is never persisted.
- Five failed attempts block further PIN verification until the logout/reset path. A correct PIN resets the counter.
- Optional biometric unlock is checked against device capability, prompted when the lock screen appears, and retains PIN fallback.
- The gate hides protected content while locked and relocks on app lifecycle transitions. Patient and doctor settings expose enable/change/disable and biometric preference; the authenticated app gate covers patient, doctor/clinic and admin sessions.
- Forgot-PIN logout is available from the lock screen. If secure storage cannot be read, the gate fails closed and offers logout instead of showing protected content.
- Flutter analyze and widget tests passed on commit `f16940b7`, including PIN validation/storage, attempt lockout, lifecycle relock, unlock/disable, forgot-PIN logout and secure-storage read failure. Android release APK builds and the latest iOS foundation build were still running/queued at the time of this note; no physical-device biometric or lifecycle test is claimed.
- Android generated runners disable backup and cleartext traffic; iOS runner configuration includes the Face ID usage description. Signed iOS distribution was not run.


## Doctor appointment revenue parity (2026-12-19)

- Migrated the legacy doctor-entered appointment payment amount to a central PostgreSQL ledger. Only the owning doctor can record a positive amount in SYP/EUR/USD, only after an appointment is completed, and each appointment accepts one immutable entry.
- Doctor appointment cards can record and display the manually received amount; clinic analytics totals recorded revenue separately by currency and appointment count. UI/API wording explicitly says this is manual reporting, not electronic payment verification.
- PostgreSQL CI covers completed-appointment restriction, recording, duplicate rejection, list persistence and analytics aggregation.


- Emergency doctor discovery now matches the legacy eligibility rule: approved doctor plus explicit emergency availability. It does not incorrectly hide an emergency contact solely because the doctor subscription is inactive; booking eligibility remains separately enforced.


## Admin parity follow-up (2026-12-19)

- Restored legacy subscription overview indicators in the PostgreSQL admin API and Flutter dashboard: active subscriptions, expired subscriptions, subscriptions expiring within seven days, confirmed renewals, and the last 100 successful payments.
- The total account metric excludes admin operator accounts, matching the legacy patient/provider total. Migration 022 adds `doctor_profiles.provider_type` (`doctor`/`clinic`): shared API authorization remains `role=doctor`, while registration, login, refresh and `/me` preserve `accountType=clinic`; admin totals, clinic/doctor metrics, distribution and account cards distinguish both types. Existing rows default to `doctor` because already-normalized clinic identities cannot be reconstructed without their original source data.
- Admin account search now returns specialty, whether a professional profile exists, approval status, latest subscription status and expiry, with a 200-account cap matching the old list. Approval is disabled when the professional profile is absent, and expired active rows are displayed as expired.
- The admin account tab is scoped to provider accounts (normalized doctor role) rather than patient/admin accounts, matching the legacy provider-only list; patient totals remain in the overview.
- Cash subscription grants remain available to admin for doctor accounts even before professional approval, matching the legacy admin action. Cancellation now cancels every active subscription row for the doctor because the normalized database can retain multiple historical rows for one account.
- Opening the admin overview now expires overdue active subscriptions and writes a `subscription.expired` audit event, restoring the legacy dashboard's expiry maintenance behavior. The dedicated CI assertion for this expiry path is queued/running and is not yet counted as passed.
- Evidence: admin migration run [50521967126](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50521967126) passed Flutter analyze/widget tests and PostgreSQL admin integration for subscription metrics, account specialty/profile state, and total-account counting. Run [50521808136](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50521808136) passed the admin grant-to-pending-doctor test. Run [50521898991](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50521898991) passed the cancellation-all-active-subscriptions test.
- The expiry-maintenance assertion passed PostgreSQL integration and Flutter checks in run [50522110374](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50522110374). Android release APK, signed APK, and iOS unsigned build checks are also still running on the matching Flutter source revision; no physical-device test or live S3 upload is claimed.


## Admin UI and history parity update (2026-12-19)

- Restored the legacy four subscription-duration choices (1/3/6/12 months) as selectable chips and restored a confirmation dialog before subscription cancellation.
- Subscription history now exposes the latest corresponding audit action (grant, renewal confirmation, cancellation or expiry), action timestamp and actor (admin/system), and sorts by latest action. This keeps the event audit trail in the central database while the audit-log page retains the full event record.
- The admin account list is provider-only, matching the old doctor/clinic list; provider_type distinguishes doctor and clinic accounts.

- Clinic parity evidence: admin migration run [50523044028](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523044028) passed clinic registration, accountType response, admin account search and separate clinic statistics. Run [50523059770](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523059770) passed PostgreSQL tests for clinic login, refresh and authenticated /me, plus Flutter widget tests. Latest combined admin validation [50523129406](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523129406) passed PostgreSQL integration and Flutter analyze/widget tests on commit 3fae066b.
- Latest admin validation [50522618303](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50522618303) passed both PostgreSQL HTTP integration and Flutter analyze/widget tests on commit 3b800026. Role-denial and provider-only list checks passed in [50522456256](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50522456256); cancellation-action history passed in [50522548902](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50522548902); expiry-action history passed in [50522562365](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50522562365).
- The iOS foundation build passed in [50523489605](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523489605). Android unsigned and signed builds are being retried with the corrected repository order in [50523894271](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523894271) and [50523900634](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523900634). No physical-device install/biometric test or live S3 bucket operation is claimed.

- Restored the legacy GitHub repository shortcut in the admin app bar using `url_launcher`. The old Firebase Console shortcut is intentionally not carried forward because the migrated app uses the central PostgreSQL/API stack and no Firebase service.
- The separate `/admin/stats` endpoint now also returns total provider/patient accounts and provider-type distribution; PostgreSQL integration and Flutter checks passed in [50523379660](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523379660).
- An earlier admin CI run failed at the clinic-count assertion because its fixture treated a doctor's clinic_name as a separate clinic account. The fixture was corrected to register a clinic account with provider_type=clinic; subsequent runs [50523044028](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523044028), [50523059770](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523059770), [50523092843](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523092843), and [50523129406](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523129406) passed the clinic and session-parity checks.

- Admin notifications list/read integration passed in [50523583956](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523583956); database monitoring (`SELECT 1` plus role counts) passed in [50523693719](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523693719).
- A signed APK attempt hit HTTP 502 from the Aliyun Maven mirror while resolving an ASM artifact. Updated both Android workflows so official Google/Maven Central/Gradle Plugin Portal repositories are tried before Aliyun fallbacks. New unsigned/signed build runs [50523894271](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523894271) and [50523900634](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523900634) are still running; the older failed attempt is not treated as a successful build.

- Latest admin validation and Flutter analyze/widget tests passed on commit `fd9d166f9ba66dcfa0c0b0f87e5d7448cbd1ad87` in [50535016259](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50535016259). Android unsigned APK build and artifact upload passed in [50523894271](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523894271); signed APK build, signature verification and artifact upload passed in [50523900634](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523900634). iOS foundation build passed earlier; no signed IPA/device installation is evidenced.


## Android release and admin batch closure (2026-12-19)

- The official-repository-first Maven fallback correction was verified by the Android unsigned build run [50523894271](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523894271): Flutter analyze, widget tests, release APK build and artifact upload all completed successfully. Artifact: `sehati-flutter-android-apk` (ID `17323878335`, SHA-256 `e155c570bf61ef578bf75588f72956daf12c69f0a30f6526209fb619d9b1eedf`).
- The signed Android release run [50523900634](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523900634) completed successfully, including release APK build, APK signature/package verification, installation filename generation, artifact upload and signing-key cleanup. Artifact: `sehati-android-signed-release` (ID `17324810578`, SHA-256 `b84cc41cf1f8821ce0f3d14afe71aad8a8261b74672001373755b00650386213`). Secret values and signing material were not read or exposed in this audit.
- Admin validation run [50523997008](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50523997008) completed successfully for both Flutter checks and PostgreSQL integration, including the latest admin feature set.
- Therefore the code/CI portion of the admin migration batch is closed. This does not claim physical-device installation, upgrade-over-existing-app verification, biometric verification, or live S3 object operations; those remain explicit external/device-dependent checks.


## Audit reconciliation (2026-12-19)

- Corrected the stale specialty status: the catalog and discovery behavior are present in Flutter and the general Flutter analyze/widget suite passed, but no dedicated specialty regression test or physical-device pixel-parity evidence is claimed.
- Corrected the migration inventory: this branch contains migrations 001–016 and 018–022; 017 is absent. The historical doctor batch applied 001–013, and later migrations were added in subsequent batches. The latest PostgreSQL 16 workflow applied all migrations present on the branch.
- Replaced the stale initial test-evidence disclaimer with a historical-baseline note; subsequent sections carry the actual completed CI evidence.
- Verified branch head before this audit update: `fd9d166f9ba66dcfa0c0b0f87e5d7448cbd1ad87`; admin/PostgreSQL 16/Flutter run `50535016259` succeeded. Android unsigned run `50523894271` and signed release run `50523900634` succeeded, including signature verification and artifact upload for the signed APK.

## Doctor patient directory (2026-12-20)

- Restored the legacy patient-list capability in Flutter: search by patient name/phone, all/new/follow-up filters, appointment count and latest appointment, with navigation to patient files.
- Added a doctor-only PostgreSQL endpoint scoped to the signed-in doctor; cancelled appointments are excluded and approved/active subscription is required.
- PostgreSQL 16 HTTP CI checks the real patient row and appointment aggregation, plus HTTP 403 for patient and admin roles. This read-only endpoint has no mutation rollback path.
- Feature commit: `88ff4e6077304fe526e125682d667989bb411201`.
- PostgreSQL 16/admin validation: [run 50571483984](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571483984) — success.
- API checks: [run 50571483968](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571483968) — success.
- Android build: [run 50571483938](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571483938) — success.
- Signed Android release: [run 50571484005](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571484005) — success; artifact `sehati-android-signed-release`, SHA-256 `cd37fceac5be8bd1169d0617533ab6f1fb083aa7382afa1ee0e80eb04ea86a50`.
- API container: [run 50571484002](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571484002) — success.
- iOS foundation: [run 50571483951](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571483951) — success.
- Device verification is not claimed.


## Clinic branch activation and map-link parity (2026-12-20)

Compared the legacy `ClinicBranches.kt` flow with Flutter and the centralized doctor API. Restored the per-branch active switch and optional Google Maps URL in Flutter, API persistence, and public visibility rules. Migration `023_doctor_branch_activation_map_url.sql` adds `is_active` (default true) and `map_url`. Doctor-owned branch listing returns both fields; public branch discovery excludes inactive branches. Map URLs are restricted to HTTPS Google Maps hosts. CI exercises create, update, read-back, public exclusion, and rejection of an unsafe URL against PostgreSQL 16. The first CI attempt applied migration 023 and passed branch create/update/read-back, but the public-list assertion received HTTP 401 because the test sent no bearer token. The API is mounted behind authentication; the test was corrected to use the registered patient token. Flutter analysis also caught a literal escaped newline accidentally inserted between two methods; that syntax issue was corrected. The failing run URLs are Admin validation #50584701841, Android build #50584701918, signed release #50584701900 and iOS foundation #50584701859. These are failed attempts, not successful evidence. This entry remains provisional until corrected runs are green; no production migration or device verification is claimed.


## Doctor profile parity batch — 2026-12-20

The legacy `Doctors.kt` profile editor includes optional hospital name and hospital working-hours fields. The Flutter doctor profile previously omitted these fields even though the old profile exposed them. Added editable Flutter fields and round-trip persistence through the existing `doctor_profiles.profile_data` JSONB (no schema migration required). The doctor profile API now returns and updates `hospitalName` and `hospitalHours` using parameterized profile updates. The PostgreSQL 16 integration workflow saves both values and asserts they are returned unchanged. This batch is not complete until the workflow run for its feature commit is green; no physical-device verification is claimed.


### Hospital profile CI correction

The first run for commit `f8df75f` failed in `postgres-integration` because the profile read assertion expected hospital fields but the test PUT payload did not send them. The API route correctly merges the hospital fields into `profile_data` using the existing parameterized JSONB update. Corrected the CI fixture to send both values; the earlier failure is retained as evidence and this feature remains pending until all workflows pass on the corrected commit.


## Doctor analytics improvement batch — 2026-12-20

- Audited legacy `DoctorAnalytics.kt` against the existing Flutter page and PostgreSQL API. The core counters and manually recorded revenue were already present in the central API, but the Flutter page exposed no period selector, rendered daily activity as plain text rows, and had no actionable retry state.
- Improved Flutter analytics with selectable 7/30/90/365-day windows, responsive metric cards, visual daily activity bars with accessible text semantics, safer numeric display, and an explicit retry action. Requests remain scoped to the authenticated doctor's API endpoint; revenue remains separated by currency and is explicitly labelled as manually recorded, not payment verification.
- Added widget coverage for daily activity totals, completed counts, zero values and malformed numeric input.
- Added a PostgreSQL HTTP integration assertion that an invalid analytics date range is rejected with HTTP 400. Existing integration coverage verifies successful analytics and revenue aggregation from a completed appointment.
- Feature implementation commit and workflow evidence will be recorded after the matching CI runs complete. No production deployment or physical-device verification is claimed.


## Doctor booking availability control (2026-12-20)

Compared legacy `DoctorHome.kt` availability switch with Flutter `doctor_profile_page.dart` and the central doctor profile API. The old flow allowed booking availability only after approval and an active subscription; Flutter had omitted the switch even though the API field existed. Flutter now loads and saves `isAvailable`, shows the approval/subscription reason when unavailable, and prevents enabling the switch unless both conditions are true. The API independently enforces the same rule and returns HTTP 403 for attempts to enable availability before eligibility; GET profile exposes the active-subscription state for the UI. The admin PostgreSQL integration workflow now attempts to enable availability for an unapproved doctor without an active subscription and expects HTTP 403, then the existing eligible-doctor test enables it successfully. Awaiting all workflow results for the feature commit; no physical-device verification claimed.


## Doctor prescriptions and lab requests parity update (2026-12-20)

- Compared legacy `Prescriptions.kt` and `PatientPrescriptions.kt` with Flutter doctor clinical actions, doctor-issued document list, patient prescriptions UI, and central API.
- Added migration `024_prescription_document_types.sql`: prescriptions now retain document kind (`rx` / `lab`) and free-text document body; the existing appointment foreign key is reused.
- Doctor issue flow now supports both structured medication prescriptions and free-text lab requests, requires a confirmed/completed appointment belonging to the same doctor and patient, and asks the doctor to review before sending. Patient and doctor lists display both document types; hiding remains one-sided and does not erase the other party's record.
- Added PostgreSQL 16 HTTP integration assertions for both document kinds, appointment linkage, patient/doctor reads, patient-role denial, invalid appointment denial, and empty lab request validation. All SQL values remain parameterized and prescription creation is transactional.
- **Not fully migrated yet:** legacy Arabic speech dictation (microphone/OS recognizer) is not implemented in Flutter; it remains a documented parity gap pending microphone permission and real-device validation. No APK/iOS build or device test is claimed.
- Verification status: pending PostgreSQL 16 and Flutter analyze/widget checks. An audit-only follow-up commit is used to request the migration validation workflow without changing app build inputs; do not mark the batch complete until that run is green.


### First integration attempt — corrected

- Run [#50588140824](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50588140824) applied migration 024 successfully, passed JavaScript syntax checks, and Flutter analyze passed. PostgreSQL HTTP integration reached prescription creation, then failed with the exact database error: `could not determine data type of parameter $4` in the notification's `jsonb_build_object(...,'kind',$4,...)` expression.
- Root cause: PostgreSQL could not infer the parameter type inside the variadic JSON builder. Corrected by explicitly casting the bound value to `$4::text` in commit `1e271902ba5337f25360c209c28393f1495acf42`. No test was weakened. Re-run validation is required before this feature can be marked complete.


### API workflow fixture alignment — 2026-12-20

- API checks run [#50588217776](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50588217776) failed after the appointment was confirmed and the legacy prescription fixture called `POST /api/v1/doctor/prescriptions` without `appointmentId`. The route correctly returned HTTP 400; curl reported `curl: (22) The requested URL returned error: 400`.
- Updated `.github/workflows/sehati-api.yml` to send the already-created confirmed `$APPOINTMENT_ID` and explicit `kind: rx` in commit `0840b931d1306213be3edb391ff88e0cd43c1595`. This preserves the new appointment-ownership guard. Re-run API checks before declaring the feature verified.


### Arabic speech dictation parity follow-up (2026-12-20)

- Legacy `Prescriptions.kt` used Android `RecognizerIntent` with `EXTRA_LANGUAGE=ar` and appended recognized words to the current document body. The migrated Flutter clinical-actions screen previously had no microphone control.
- Added Arabic speech-to-text input to the doctor prescription/lab-request text fields. Recognized text is appended without replacing manually entered text; the doctor can stop dictation and must still review/approve the complete document before sending. Unsupported recognition services and microphone errors are surfaced without claiming success.
- Added Android RECORD_AUDIO and iOS microphone/speech-recognition usage descriptions to the generated runner configuration workflows. Partial speech results replace the current dictated segment instead of duplicating earlier partials; the target field is read-only while dictation is active.
- Added unit tests for transcript append, empty results and duplicate final results.
- Android/iOS build workflows are now manual-dispatch only during feature migration; final builds remain deferred until all features have been transferred as requested.
- Pending verification: PostgreSQL/API and Flutter checks on the feature commit; real microphone permission and Arabic recognition must still be verified on physical Android/iOS devices. No device-level recognition is claimed.


## Medication reminder expiry hardening (2026-12-20)

- Added strict ISO date-only parsing; malformed non-empty end dates now fail closed rather than leaving a recurring reminder active indefinitely.
- Added local-plan expiry reconciliation: expired active plans are deactivated and their scheduled notifications cancelled.
- Reconciliation runs when the medication screen is opened and when the app returns to foreground, covering offline periods and timezone/date changes observed on resume.
- Added deterministic date-boundary and malformed-date unit tests.
- Boundary: this does not prove OS delivery while the app is force-stopped, nor does it replace device-level reboot/DST testing. Android boot restoration still depends on the generated notification boot receiver; iOS delivery and pending-notification limits require physical-device validation.


## Central server notifications — 2026-12-20

- Corrected the previous implementation: migration 025 and its FCM HTTP v1 worker were not compatible with the user's explicit no-Firebase requirement.
- Added migration 026 to remove the FCM outbox, provider-specific device-token table, and enqueue trigger; it adds a PostgreSQL `NOTIFY` trigger carrying only the recipient user ID and notification ID.
- Replaced the FCM dispatcher with a server-owned PostgreSQL LISTEN service and authenticated SSE endpoint `GET /api/v1/notifications/stream`. Notification contents remain in PostgreSQL and are fetched only for the authenticated recipient. Existing `GET /api/v1/notifications` remains the reconnect/history recovery path.
- Removed FCM credentials from `.env.example`, removed FCM service code/tests, and updated the API integration workflow to verify a real notification event reaches an authenticated SSE subscriber.
- Added a Flutter SSE client to ApiClient and connected the notifications screen to live server events while that screen is open. It reconnects after stream interruptions and refreshes access credentials when the API returns 401.
- No Firebase/FCM dependency or credentials are used by this server notification transport. SSE is live only while the app can maintain its connection; it does not wake a suspended/force-stopped app. iOS APNs direct integration and Android background delivery are explicitly not claimed as completed.
- No secrets were read, written, or committed. No server deployment or mobile build was performed.

### Verification status
- API checks [run 50592605806](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50592605806) — success: Node syntax/unit tests, PostgreSQL 16 migrations, authenticated SSE delivery integration.
- Admin migration validation [run 50592605838](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50592605838) — success: Flutter analyze, 20 widget/unit tests, PostgreSQL 16 admin integration.
- API container check [run 50592605777](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50592605777) — success: Docker image build and production Compose validation; no deployment.
- The automatically-triggered Android check [run 50592604861](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50592604861) reported failure with zero jobs; no Android build ran.
- Physical-device delivery and reliable OS-level background push remain outstanding.


## Specialty discovery regression coverage — 2026-12-20

- Extracted Arabic search normalization and specialty filtering into a pure discovery layer used by DoctorsPage.
- The all-specialties view retains the full catalogue, with the requested twelve entries sorted first in the specified order; remaining entries remain available by scrolling.
- Arabic normalization handles أ/إ/آ → ا, ة → ه, ى → ي, and removes whitespace/diacritics.
- Popular and nearby filters use their supplied live request/distance order; the children filter uses specialty names and aliases.
- Specialty-card taps open DoctorsPage pre-filtered to the selected specialty.
- Added regression tests for ordering, Arabic normalization, alias search and all filter modes. CI/device verification is pending.
- The requested twelve 3D PNG files, specialty widget-interaction tests, and signed APK certificate comparison are not yet complete and are not claimed here.


## Specialty discovery and signed APK identity checks — 2026-12-20

- Commit `af2b6130d2d087fcd43e56af0e90c5cea9408f7c` extracts Arabic specialty search/filter logic and adds regression tests. The feature code has been pushed only to `migration/ios-flutter-bootstrap`.
- The signed release workflow now downloads the latest successful signed APK artifact from run [50571484005](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50571484005), prints current and baseline certificate SHA-256 fingerprints, and fails if they differ.
- It also prints package, application label, versionCode and versionName; it asserts package `com.sehati.app`, unchanged app label versus the baseline, and versionCode equal to `GITHUB_RUN_NUMBER`.
- Workflow update is committed but has not yet been run manually. No new APK, current certificate fingerprint, or upgrade-compatibility result is claimed.
- The twelve generated 3D PNG files are prepared locally but are not yet committed under `flutter_app/assets/specialties_3d/`; pubspec and asset guard remain pending. Widget-level interaction tests and device pixel-parity remain pending.


### Specialty discovery compile correction

- The first validation attempt on [run 50602001698](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50602001698) failed in Flutter analyze because the new `initialSpecialty` constructor field had not been added to the widget declaration, and the previous local helper/featured-order constant remained unused.
- Corrected the widget constructor/field and removed the duplicate unused declarations. PostgreSQL integration passed in that run; Flutter validation must be rerun on this correction commit.


### Baseline APK selection correction

- Checked the branch's signed-release history and found a later successful signed APK than the earlier baseline: run [50588975087](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50588975087), artifact ID `17350927148`, artifact SHA-256 `9bc4d38b6b066f6d24ad3c8bfe78709b956f4e88e17f606c8701f1faa58b2bc3`.
- Updated the release workflow's certificate comparison baseline to that latest successful signed release. Its certificate fingerprint will be read by `apksigner` during the next manual release run; artifact ZIP digest is not the signing-certificate fingerprint.


### Arabic search normalization test correction

- Flutter run [50602185519](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50602185519) passed analyze but failed two specialty tests: the raw Dart regex was double-escaped, so it matched literal backslashes instead of whitespace/Arabic diacritics.
- Corrected the regex to remove whitespace and Arabic diacritics. PostgreSQL integration passed in that run; revalidation is pending.


### Children filter test expectation correction

- The Arabic normalization fix is in commit `3418759d3a5ad3f886247bb50c2310ff745657ff`.
- Tightened the children-filter regression assertion to verify the known pediatric, newborn and maternal-fetal entries explicitly, rather than incorrectly checking only aliases and omitting the item names.
- Revalidation remains pending.


### Requested specialty display labels

- Added display labels matching the requested twelve Arabic names while preserving the original catalogue/backend specialty keys used for doctor lookup.
- Added a regression assertion for the exact twelve displayed labels and their order. CI pending.


### Specialty screen navigation and unread badge

- Changed the header notification badge from a one-time Future read to the notifications stream, so the unread count refreshes when notification data changes.
- Updated the nearby bottom-navigation label to `الأطباء القريبين` and added an accessible `الرئيسية` tooltip to the raised home action.
- This is UI code only; the new 3D PNG folder and signed APK run are still pending.


### Children filter precision correction

- Flutter run [50602443285](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50602443285) passed analyze and the Arabic normalization/search/first-twelve tests, but the children filter was too broad because it treated pediatric aliases on general adult specialties as pediatric entries.
- Tightened the filter to use the specialty's own normalized name (children, newborn, or maternal-fetal) rather than unrelated aliases. The PostgreSQL integration job passed. Revalidation pending.


### Specialty filter widget coverage

- Extracted the four filter chips into a reusable widget and connected its selected state to the DoctorsPage filtering/location logic.
- Added a widget test that taps each chip and verifies the selected state actually changes. Data-order/search behavior remains covered by the specialty discovery unit tests.
- CI pending.


### Specialty filter widget test harness correction

- Flutter run [50602645011](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50602645011) reported that the current Flutter test API does not expose `TestFlutterView.setPhysicalSize` or `setDevicePixelRatio`. The app analysis found no new Dart errors beyond those two test-harness calls.
- Removed the unsupported test-view sizing calls; the chip widget test uses the standard test viewport. Revalidation pending.


### Live unread notification badge

- The specialties header now subscribes to the authenticated server notification event stream and re-fetches the unread notification count when an SSE event/reconnect arrives.
- This updates the badge while the app can maintain its foreground SSE connection. It does not claim background wake-up or OS push delivery.


### Newborn specialty filter edge case

- The previous CI run [50602742383](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50602742383) confirmed the filter-chip widget test passes, but the children filter test still omitted the newborn entry.
- Changed newborn detection to match the stable `حديثي` + `ولاد` name fragments and added a direct normalization assertion for `حديثي الولادة`. Revalidation pending.


### Previous signed APK identity verified offline

- Downloaded the latest successful release artifact from run [50588975087](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50588975087) and inspected the APK's v2 signing block.
- Baseline certificate SHA-256: `B22D4E76867F41197A946C9902DA93854C05823D00ED199EF7115FF22AA57DB0`.
- Baseline APK metadata: package `com.sehati.app`, app label `طريق صحتي`, versionName `1.0.0`, versionCode `190`.
- The release workflow now asserts this exact baseline certificate and metadata, then compares the newly built APK's certificate, package and app label, and verifies the new versionCode remains `GITHUB_RUN_NUMBER` with unchanged versionName.
- Repository source catalogue parity checked against Kotlin `Specialties.kt`: 83 specialties in Kotlin and 83 in Flutter, with no missing or extra names. The requested 12 are the first 12; 71 remain after them. No 12 additional specialties have been invented to reach 95.


### Normalized newborn test expectation correction

- The latest Flutter run [50602898240](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50602898240) passed the first-twelve, search, children-filter and filter-chip widget tests. One normalization assertion expected a space even though the required normalizer removes all spaces.
- Corrected the expected normalized string to `حديثيالولاده`; all other specialty tests in that run passed. Revalidation pending.


## Latest validation — 2026-12-20

- Commit under test: `215ebd361b200442fab7a7f1491dc7ae38d2d74c`.
- [Admin migration validation run 50603037480](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/50603037480): SUCCESS.
  - Flutter analyze: passed.
  - Flutter tests: 25 passed, including specialty first-twelve order, Arabic normalization, normalized search, popular/nearby/children/all filtering, and filter-chip widget interaction.
  - PostgreSQL integration: passed.
- The separate `flutter-android-check.yml` run 50603036065 failed with zero jobs; no Android build was executed by that workflow.
- The signed release workflow remains `workflow_dispatch` only and has not been manually dispatched. No new APK or current certificate fingerprint exists yet. The previous successful APK baseline fingerprint and metadata are recorded above.
- Outstanding: commit the 12 individual 3D specialty PNGs and banner into `flutter_app/assets/specialties_3d/`, declare the folder in `pubspec.yaml`, add the 12-file asset guard, then manually run the signed release workflow and inspect its artifact/fingerprint output.

### 3D specialty artwork connected — 2026-12-20

- Uploaded and verified all 12 individual specialty PNGs plus `specialties_banner.png` under `flutter_app/assets/specialties_3d/` on `migration/ios-flutter-bootstrap`.
- Connected the 12 featured specialty keys to their corresponding PNG files in the Flutter specialty grid; non-featured specialties continue using the existing legacy artwork path.
- Replaced the banner's icon-only illustration with the supplied banner PNG, retaining a visual fallback if the asset cannot load.
- Registered `assets/specialties_3d/` in `pubspec.yaml`.
- Added an Android CI guard that fails if any of the 13 required PNGs is missing.
- Changes are committed on the migration branch. Flutter analyze/tests for this exact asset-wiring revision and the new signed APK have not yet been confirmed. The standalone Android check workflow continues to report zero jobs; no new APK or new signing fingerprint is claimed.


## Batch 0 — build workflow isolation (2026-12-23)

- On the owner's explicitly selected `main` branch, the signed Flutter Android release workflow is now manual-dispatch only; automatic push triggers for `main` and the former migration branch were removed. This prevents feature commits from starting signed APK builds.
- The legacy Kotlin `build.yml` was inspected and already uses `workflow_dispatch` only; it remains present and unchanged.
- To preserve validation on the selected working branch, the PostgreSQL 16 + API + Flutter analyze/test migration-validation workflow now runs on pushes to `main`. The separate Flutter Android validation workflow retains its migration-branch and pull-request triggers.
- No workflow was deleted and no official signed-release workflow was dispatched. A routine Android-check run did build and upload an APK before the later correction recorded below; that build/upload step has since been removed.
- Pending: verify the resulting main-branch CI runs are green before proceeding with API diagnostics and UI parity work in batch 0.

- Follow-up correction: the standalone Flutter Android check includes a release APK build step, so its original push scope is retained rather than adding `main`; the main-branch PostgreSQL + Flutter analyze/widget validation remains in `admin-migration-check.yml`. This avoids scheduling APK builds from normal main commits.


## Batch 0 follow-up — dark default and API diagnostics tests (2026-12-23)

- Root cause: `AppThemeController` initialized to `ThemeMode.light` and interpreted every stored value other than the literal `dark` as light. A clean install therefore opened in light mode despite the dark neon theme already being defined in `main.dart`.
- Corrected the default to dark and made only an explicit saved `light` value opt into light mode. Existing explicit dark/light user choices remain respected.
- Added automated tests for fresh-install dark mode, persisted light-mode preference, missing API URL rejection before network I/O, and the API diagnostics screen's unconfigured-server message.
- The release workflow already checks that `SEHATI_API_BASE_URL` is non-empty and HTTPS before any release build; `ApiConfig.endpoint` also rejects an unset/invalid runtime URL. No secret values were read or printed.
- The diagnostics page is reachable from the patient profile under "تشخيص اتصال الخادم".
- Pending: run Flutter analyze/widget tests on this commit; visually inspect the 360px / 1.3 text-scale layout and compare specialty screen against reference 78071; commit and integrate the twelve dedicated 3D assets; review the duplicated drawer control and specialty screen's hard-coded light palette.


## Batch 0 follow-up — duplicate patient drawer menu (2026-12-23)

- Root cause: the patient `Scaffold` has a `Drawer`, so `AppBar` automatically supplies its leading drawer button; the app also inserted a second manual `menu_rounded` action. Removed the redundant manual action and retained Flutter's standard single drawer control.
- Added a widget test at a 360px viewport and 1.3 text scale. It asserts exactly one drawer menu control and no layout exception.
- Pending: run CI for the new test, inspect tab-bar overlap on device-size layouts, and complete the exact specialty screen / 3D asset review against reference 78071.


## Batch 0 follow-up — patient tab bar contrast and narrow-screen validation (2026-12-23)

- The patient bottom bar and active/inactive tab colors previously remained white/purple regardless of app theme. They now use the dark neon palette in dark mode and preserve the existing purple/white palette in light mode.
- The centered home action also uses the neon cyan accent in dark mode while retaining the purple light-mode appearance.
- Expanded the 360px / 1.3 text-scale widget test to render the complete patient shell, including its bottom navigation, and assert the four tab labels remain present with no Flutter layout exception and only one drawer control.
- This is a widget/layout assertion, not a substitute for a physical-device visual check at 360dp or the requested screenshot comparison.


## Batch 0 follow-up — no APK from routine CI (2026-12-23)

- Removed the `Build release APK` and `Upload APK` steps from `flutter-android-check.yml`. The workflow remains present and retains its manual, migration-branch and pull-request triggers, Android configuration checks, `flutter analyze`, and `flutter test`; it no longer creates APK artifacts during routine checks.
- Expanded the main-branch migration-validation path filter to cover all workflow YAML files and added a YAML parser validation step. PostgreSQL integration and Flutter analyze/widget tests remain enabled on `main`.
- The signed release workflow remains manual-only; Kotlin `build.yml` remains manual-only. The official signed release workflow is not dispatched during migration.
- Historical correction: run [51269383732](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51269383732) completed its Android release APK build and artifact upload before this correction. That artifact was generated by the routine Android-check workflow; no official signed-release dispatch was performed. Future routine CI no longer builds or uploads APKs.


### Follow-up correction — tab bar color implementation syntax

- The first theme-aware tab-bar edit had an unmatched closing delimiter in `_navButton`; Flutter Analyze caught it before widget tests ran (run [51270952944](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51270952944)).
- Rewrote the tab button with explicit local active/inactive colors and formatted widget nesting. The failed CI run is retained as evidence; the corrected commit is subject to a fresh full CI run.


## Batch 0 follow-up — specialty screen follows dark neon theme (2026-12-23)

- The specialties page previously forced a light background, white search field/cards/drawer and purple-only active controls even when the app theme was dark. It now resolves its surface, text, border and accent colors from the active theme: midnight/navy surfaces, light text and cyan accents in dark mode; the existing purple/white palette remains in explicit light mode.
- The specialty filter chips and doctor result cards follow the same theme palette. The 12 3D artwork assets and banner were verified in the repository tree as 12 non-empty PNG files plus the banner, and their specialty-to-file mapping is present in `_specialtyArtworkAsset`; the Android CI asset guard passed on the preceding commit.
- The complete patient-shell 360px / 1.3 test now runs under a dark Material theme. Exact screenshot parity with reference 78071 remains unverified because that reference image is not available in the current conversation or Library search results.


### Follow-up correction — theme-aware specialty widget constants

- The first dark-palette pass introduced runtime color variables into two constant widget subtrees. The follow-up removes those invalid const contexts and applies the theme's muted text/accent to empty, loading and error states as well as separators. The latest Analyze run is the source of truth for verification.


## Batch 0 follow-up — specialty grid compared with Kotlin reference

- Compared Flutter specialty discovery against Kotlin `Specialties.kt` and `SehatiTheme.kt`: the Kotlin screen uses a dark navy/cyan hero, dark gradient search, group headings with neon rules, and three-column specialty tiles with a large illustration above a dark label plate. The prior Flutter grid used compact horizontal icon/text cards and omitted group headings.
- Reworked Flutter's all-specialties view to render the ten Kotlin specialty groups, neon section separators and larger 3D image tiles with label plates. Search results and popular/nearby filters retain their own ordering; group headings are used for the unfiltered full catalogue. The 12 featured 3D image mappings and legacy fallback assets are retained.
- Updated the hero to the dark navy/cyan Kotlin visual language and increased the banner art size. Doctor results remain below the specialty catalogue so the existing Flutter directory feature is not removed.
- Exact screenshot parity with reference 78071 is still unverified; the screenshot itself could not be retrieved from the current conversation or Library.


### Follow-up correction — long specialty group headings at 360px

- The first grouped neon-grid widget test found horizontal RenderFlex overflows in the group-header row, especially for long labels such as `التخصصات التشخيصية والمخبرية`, at a 360px viewport and 1.3 text scale. Flutter Analyze passed; the widget test correctly failed before acceptance.
- Root cause: the group title was laid out at its intrinsic width beside two decorative rules and fixed spacing. Wrapped the title in `Flexible`, allowing up to two lines without clipping, and added an assertion for the longest group label. Verified on main commit `e64d3000a95499d9871a53bb8f5c982e46e24471` and audit commit `9bc795a121acc0df64529eec3cbc9cd73ec59eb4`; [Admin migration validation run 51272290600](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51272290600) passed Flutter Analyze, all widget tests (including the 360px / 1.3 group-header test), PostgreSQL 16 migrations/API integration and workflow YAML validation.


## Batch 0 consolidated validation — 2026-12-23

- Current working branch: `main`; latest audited code commit: `e64d3000a95499d9871a53bb8f5c982e46e24471`; latest audit-only commit: `9bc795a121acc0df64529eec3cbc9cd73ec59eb4`.
- Green main-branch validation: [run 51272290600](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51272290600) — YAML validation, Flutter analyze, widget tests, PostgreSQL 16 migrations and API integration all passed. Companion workflow runs for Firebase Functions, Firestore Rules, specialty artwork and Chat Push Worker also passed on the same audit commit.
- The patient-shell test renders the full patient shell at 360x800 with text scale 1.3, checks one drawer menu, all four tab labels and the longest specialty group heading, and asserts no Flutter layout exceptions.
- API diagnostics: missing API base URL is rejected by `ApiConfig.endpoint`; release workflow refuses an empty or non-HTTPS `SEHATI_API_BASE_URL`; diagnostics page reports the unconfigured state; PostgreSQL/API CI exercises the real `/healthz` route. No production server was modified.
- Specialty screen: the 83-entry Kotlin catalogue and 10 group names are retained; 12 3D specialty PNGs and the banner are present and wired; dark neon theme and grouped tile styling are implemented. Exact screenshot comparison to reference 78071 and physical-device visual review remain pending because the reference image is unavailable in current chat/library and no device was connected.
- Build isolation: `flutter-android-release.yml` and Kotlin `build.yml` are `workflow_dispatch` only. Routine `flutter-android-check.yml` retains validation triggers but no longer builds or uploads APKs. No signed-release workflow was dispatched. Historical accidental routine APK build is documented above.
- Batch 0 remains **partial**, not complete, until reference 78071 is supplied for exact visual comparison and the requested physical-device visual check is performed. No patient/doctor/admin feature batch has started.

## Patient home responsive layout correction (2026-12-23)

Scope: preserve Android system text scaling in the Flutter patient shell and prevent bottom-navigation label clipping on narrow phones.

- The patient shell no longer overrides the device's system text scale. Elderly mode multiplies the system scale by 1.2 instead of replacing it.
- Bottom navigation labels can wrap to two centered lines; the full legacy label "الأطباء القريبين" is preserved.
- Added a widget test for a 360px viewport with 1.3 text scaling. This new test passed in run 51275307989.
- Existing regression test patient_home_layout_test.dart failed in run 51275307989 only because a temporary shortened label did not match its expected legacy text. The original full label was restored in commit 85482aad2f3c612a48c57cb2312a36cead24ca24; no test was changed to bypass the failure.
- The replacement CI run is pending. This item remains **جزئي** until Flutter widget tests and the full CI run pass. Physical-device verification is also pending.
- No specialty screen, specialty catalog, specialty artwork, signing configuration, or APK build was changed as part of this correction.


## Patient home responsive layout — CI verification update (2026-12-23)

- Revalidated the restored full navigation label `الأطباء القريبين` on the current `main` source; no test expectation was weakened or changed.
- GitHub Actions run [51275508032](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51275508032) completed successfully: Flutter Analyze, the full Flutter widget-test suite (including the 360px / 1.3 text-scale patient-shell regression), PostgreSQL 16 migrations, API integration and admin-flow checks all passed.
- The responsive shell test verifies a single drawer control, all four bottom-navigation labels, the long specialty group heading and absence of Flutter layout exceptions at 360x800 with 1.3 text scaling. A separate test verifies the 1.3 system text scale remains effective in the patient shell.
- Source comparison against Kotlin confirms the original full nearby-doctors label and the center-home action are preserved in the Flutter navigation shell. This batch is limited to the patient-shell responsive layout; it does not claim that the separate Kotlin `PatientHome.kt` content screen has achieved full visual/functional parity.
- No APK was built and no release workflow was dispatched. Physical-device visual acceptance remains for the owner's single final app test, consistent with the no-intermediate-APK rule.

## Doctor specialty registration and patient directory filtering — 2026-12-23

Scope: doctor/clinic specialty selection during registration and patient-side filtering of the approved, subscribed doctor directory. Existing specialty catalogue, screen design, artwork, ordering and colors were left unchanged by this feature.

- The registration form loads the active specialty catalogue from the public `GET /api/v1/specialties` endpoint, because registration occurs before authentication.
- Doctor and clinic registration require a valid active `specialtyId`; the API validates it and persists the selected `specialty_id` in `doctor_profiles` as part of account creation.
- The Flutter registration repository and doctor/clinic form pass the selected specialty ID to the API.
- Automated PostgreSQL/API integration checks verify missing and invalid specialty IDs are rejected, the selected ID is persisted unchanged, and the patient directory returns the doctor only for the matching specialty.
- Visibility checks verify a doctor with an active subscription remains hidden before approval, appears in the matching specialty after approval, and is excluded from a different specialty.
- Main commit: `d3f312a941e720267f856b7b40845f8bf5ec5c9b`.
- [Admin migration validation run 51278801025](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51278801025) passed PostgreSQL 16 migrations/API integration and Flutter analyze/widget tests. Companion Firebase Functions [run 51278801040](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51278801040), specialty artwork [run 51278801028](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51278801028), Chat Push Worker [run 51278800927](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51278800927), and Firestore Rules [run 51278801060](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51278801060) also passed on the same commit.
- No APK was built or release workflow dispatched. No physical-device test is claimed; the owner will perform the complete app test on the phone after the remaining feature work. The existing specialty screen visuals/assets were not changed by this feature.


## Doctor prescriptions, lab requests and Arabic dictation — 2026-12-23

Scope: complete the Kotlin prescription and lab-request workflow in Flutter, including patient visibility, independent hide behavior, notification delivery and Arabic speech dictation.

- Doctor can create a medication prescription (`rx`) or free-text lab request (`lab`) only for the same patient and a confirmed/completed appointment belonging to the signed-in doctor; the doctor must be approved and have an active subscription.
- Prescription document and item rows are saved transactionally. The patient notification is now inserted before the same transaction commits, so a notification failure rolls back the document rather than leaving a saved prescription behind while returning an error.
- Patient and doctor lists expose both document types. Patient-side and doctor-side hiding use separate timestamps and do not delete the other party's copy.
- The Flutter clinical-actions page requires doctor review and explicit confirmation before sending. Arabic dictation chooses an installed Arabic speech locale (regional variant where available), appends recognized text without discarding manually entered text, and reports when Arabic recognition is unavailable.
- Added automated tests for Arabic transcript append/deduplication and regional/generic/missing Arabic locale selection.
- PostgreSQL/API integration checks verify prescription and lab creation, appointment ownership/status restrictions, patient and doctor reads, both notification payloads, empty lab rejection, role denial, and independent patient/doctor hiding.
- [Admin migration validation run 51279633107](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51279633107) passed PostgreSQL 16 migrations/API integration, Flutter analyze and the full Flutter widget/unit test suite. [Sehati API checks run 51279476042](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51279476042) also passed on the server transaction update.
- No APK was built, no release workflow was dispatched, and no production deployment was performed. Real microphone permission, Arabic recognition quality and speech service availability remain for the owner's final physical-device test; they are not claimed as hardware-verified here.


## Medication alarm implementation — initial Android alarm-grade pass (2026-12-23)

- Medication plans continue to be saved locally before optional account synchronization. Scheduling and snooze do not require the API or an internet connection.
- Android scheduled doses now use `exactAllowWhileIdle`; the silent inexact fallback was removed so the app does not quietly claim exact alarm timing when Android refuses the exact-alarm permission.
- The Android notification channel was versioned to `sehati_medication_alarm_v2` so the system applies the alarm-specific channel configuration: system alarm sound URI, alarm audio usage/category, maximum importance/priority, vibration, full-screen intent, ongoing notification and private lock-screen visibility.
- Android runner generation in both the validation and release workflows now declares `USE_FULL_SCREEN_INTENT`, registers the local-notification action receiver, and sets the activity to show while locked / turn the screen on. The validation workflow checks those manifest entries explicitly.
- Android 14+ full-screen intent permission and exact-alarm permission are requested through the local-notifications plugin. Availability still depends on the user's Android settings and platform eligibility; a full-screen presentation cannot be guaranteed when Android denies it.
- The 10-minute snooze also uses exact-while-idle scheduling. The taken/snooze actions remain local and update the local dose log.
- Added a Flutter regression test for the alarm notification contract and retained the existing multiple-time and end-date tests.
- Validation workflow run [51281380621](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51281380621) completed the Android runner generation, manifest validation, Flutter analyze and full Flutter widget/unit test steps successfully. No APK was built and no release workflow was dispatched.
- This is an initial alarm-grade notification pass, not a claim of verified continuous ringtone playback. Continuous ringing behavior, automatic expiry while the app remains unopened beyond the plan end date, reboot/DST behavior on a physical device, and final device acceptance remain open. The feature stays **جزئي** until these gaps are resolved.


## Medication alarm — device timezone refresh on resume (2026-12-23)

- The Flutter reminder service now refreshes the IANA timezone from the device before local medication reminders are restored or rescheduled.
- The medication page performs this refresh before expiry processing and local schedule restoration whenever it synchronizes on page entry or app resume. This refresh is local-only and does not call the API.
- Added a regression test verifying that the active timezone used by medication alarm scheduling can be changed and restored.
- This improves behavior after a timezone change when the app next resumes. It does not claim that the plugin automatically rewrites its persisted timezone metadata while the app remains unopened; that still needs a native Android time/timezone-change path and device validation.
- Continuous alarm-tone playback and expiry enforcement while the app remains unopened are still unresolved. The medication alarm feature remains **جزئي**.
- No APK was built, no release workflow was dispatched, and no production deployment was performed.


## Medication alarm — Android clock/timezone change recovery (2026-12-23)

- Android runner generation now registers a native receiver for system clock changes, timezone changes and date changes. It reads the local-notifications plugin's persisted scheduled-notification JSON using Android's platform JSON APIs, updates each daily wall-clock alarm to the current system `ZoneId`, then asks the plugin to rebuild the exact alarms.
- The receiver is generated in both the validation and production runner workflows so both Android manifests and source trees stay aligned. The existing boot receiver continues to restore scheduled notifications after device restart.
- This path is local-only; it does not require the Flutter app to be open or an internet connection when Android broadcasts the time/timezone change.
- Flutter app resume also refreshes the IANA timezone and rebuilds local medication plans, covering the next time the app is opened.
- The latest CI run [51285654629](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51285654629) passed Android runner generation, manifest validation, Flutter analyze and all Flutter tests. This workflow does not compile the generated native Java receiver into an APK, so native Java compilation remains unverified. DST boundary behavior and full reboot/time-change behavior still require emulator/device validation; the feature remains **جزئي**.
- No APK was built, no release workflow was dispatched, and no production deployment was performed.


## Medication alarm — generated Android native compilation (2026-12-23)

- Added a CI step that compiles the generated Android app Java and Kotlin source sets using Gradle `compileDebugJavaWithJavac` and `compileDebugKotlin`; it does not package or build an APK.
- Workflow run [51287040961](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51287040961) completed both Flutter analyze and widget/unit tests successfully, and the generated Android Java/Kotlin compilation step also completed successfully.
- This confirms the generated native source, including the clock/timezone receiver, compiles in CI. It does not establish physical-device behavior or resolve continuous ringtone playback and unattended end-date expiry; the medication alarm remains **جزئي**.
- No APK was built, no release workflow was dispatched, and no production deployment was performed.


## Session-wide in-app live notification delivery — 2026-12-23

- Added a shared NotificationEventHub that owns one authenticated PostgreSQL/SSE stream for the current unlocked account session and broadcasts each event to interested screens. The stream is started once and stopped when the session host is removed.
- Integrated NotificationSessionHost inside AppLockGate, so notification titles/bodies are not shown over the app-lock screen. The host also suppresses visible content while the app is not resumed.
- New events now display an in-app banner across patient, doctor and admin screens, not only while NotificationsPage is open. The existing booking-accepted sound cue is played once per notification ID.
- NotificationsPage now consumes the shared broadcast stream instead of opening a second server connection. Live page entries are deduplicated and bounded to 200; the session host bounds its seen-ID set to 300.
- Added unit tests for single-connection ownership, event fan-out, stop behavior and reconnecting across account-session boundaries.
- CI run [51301341515](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51301341515) passed workflow YAML validation, Flutter analyze, the complete Flutter widget/unit test suite and generated Android Java/Kotlin source compilation. The five companion workflows on the same source commit also passed.
- **Boundary:** this is foreground in-app delivery while the account is unlocked. It does not deliver OS notifications when the app is suspended or terminated; the previous FCM delivery pipeline was retired by migration 026 and has not been re-enabled. Background OS push remains a separate incomplete capability.
- No APK was built, no release workflow was dispatched and no production deployment or physical-device test was performed.


## UnifiedPush background notification migration

- Added migration `027_unifiedpush_subscriptions.sql` for user-scoped UnifiedPush endpoints and Web Push key material.
- Added authenticated registration, configuration, and unregister endpoints. Endpoint URLs are HTTPS-only and DNS-checked against non-public IP ranges on registration and dispatch.
- Added encrypted Web Push dispatch using `web-push`, triggered by the existing PostgreSQL notification listener. Payloads contain only the notification ID; the Android client retrieves the user's notification details over the authenticated API and displays a generic private lock-screen alert.
- Added official Flutter `unifiedpush` connector integration, explicit opt-in controls in both patient and doctor profiles, per-installation device IDs for multi-device accounts, Android notification permission request, background Dart entrypoint handling, re-registration only for authenticated opted-in sessions, and unregister-on-logout. For the no-FCM requirement, use the ntfy F-Droid build; the Google Play ntfy build may use FCM on the public ntfy.sh host.
- Required deployment configuration: `UNIFIEDPUSH_VAPID_SUBJECT`, `UNIFIEDPUSH_VAPID_PUBLIC_KEY`, and `UNIFIEDPUSH_VAPID_PRIVATE_KEY`. These are host secrets and must never be committed. If missing, foreground SSE remains available, push-config reports not configured, and endpoint registration fails closed with HTTP 503.
- The patient, doctor and NotificationsPage settings surfaces expose explicit opt-in/disable controls. An opted-in device re-registers only after an authenticated session is restored; logout removes the account endpoint while preserving the opt-in preference for the next login.
- Push endpoint validation rejects private/reserved IPv4 and non-global/documentation IPv6 DNS answers. Tests cover mixed public/private DNS results, reserved ranges and the unconfigured-registration 503 response.
- No Firebase/FCM dependency or fallback was added. Device-level delivery, distributor setup, Android force-stop/OEM restrictions, and iOS behavior remain unverified until the final phone test.


## Doctor workdays and patient booking date parity — 2026-12-23

- Added doctor_workdays.dart with the same weekday numbering as java.util.Calendar (Sunday=1 through Saturday=7), and the legacy fallback that treats a missing, empty or invalid workday list as all seven days.
- Doctor profile weekday chips now follow the Kotlin Saturday-first order. Patient appointment booking now offers only the next matching doctor workdays (up to seven dates in the next 30 days) instead of allowing dates on which the doctor is not scheduled to work.
- The server remains authoritative: if a doctor's schedule changes after the booking page is opened, the existing DAY_OFF response still prevents the booking.
- Added unit tests for default/fallback behavior, Calendar-to-DateTime mapping, next available workday generation and label order.
- CI run [51310884665](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51310884665) passed Flutter analyze, all Flutter tests and Android Java/Kotlin source compilation without packaging an APK. The five companion workflows on the same commit also passed.
- Branch-specific opening hours remain a separate item and are not claimed as completed.

## UnifiedPush and notification delivery verification update — 2026-12-23

- Android CI is pinned to JDK 17 and explicitly installs/verifies Android API 36. Generated Android plugin Java/Kotlin compile targets are aligned after plugin configuration, and Android API stubs are included in plugin Java compilation.
- API integration CI verifies that push-config reports unconfigured and that registration returns HTTP 503 when VAPID secrets are absent. The server push unit tests also cover reserved IPv4/IPv6 and mixed DNS answers.
- Android source CI run [51310884665](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51310884665) passed, including generated Java/Kotlin compilation. Companion workflows passed on the same commit. The API integration check passed on the latest server-source commit before the workflow-only/Flutter-only updates.
- No APK, release dispatch, production deployment or device test was performed. Background push remains gated until the API host receives the three VAPID secrets and the device selects a compatible distributor (ntfy F-Droid for the no-FCM path).

## Foreground notifications kept ready for first server connection — 2026-12-23

- Confirmed the authenticated SSE stream remains the default live path while the app is open and the user is signed in; it is shared session-wide across patient, doctor and admin screens and does not depend on VAPID, ntfy, Firebase or FCM.
- Confirmed Android API URL is supplied at final app build time through the existing `SEHATI_API_BASE_URL` Dart define. Added the exact deployment/build handoff command to `server/DEPLOYMENT_SHAMCLOUD.md`; once the final HTTPS API domain exists, no notification source-code rewrite is required to point the app at it.
- Android background delivery remains pre-integrated through UnifiedPush. The locally generated VAPID key pair must be installed as API-host secrets (never committed or sent in chat), and ntfy F-Droid must be selected on-device after the API is reachable.
- Current limitation: no production API host/domain is running yet, so live delivery cannot be exercised against the real server now. Foreground SSE becomes operational as soon as the API domain is deployed, configured into the final app build, and its PostgreSQL notification listener is healthy.
- No APK was built, no release workflow was dispatched, and no production deployment was performed.

## Branch-specific clinic hours enforced during patient booking — 2026-12-23

- Added migration `028_appointment_branch_schedule.sql` to retain the selected clinic branch on each appointment and index branch/day/status lookups. Existing appointments remain valid with a null branch.
- Patient booking now loads active branches, requires a branch choice when active branches exist, filters the next available dates using that branch's enabled ISO weekdays, and sends the selected branch ID with the booking request. If no branch exists, the legacy doctor-wide schedule remains available.
- The booking API is authoritative: it verifies branch ownership by doctor and active status, enforces branch-specific weekdays, start/end hours, slot duration and daily capacity, and stores the branch ID/address snapshot. Invalid or closed branch requests fail without creating an appointment. Legacy branches with no schedule retain the doctor-wide schedule fallback.
- Added PostgreSQL integration coverage for branch-required behavior, closed weekdays, invalid hours, opening-time slot calculation, and branch daily capacity. No live user data is used.
- Preserved doctor-wide weekly hours as the backward-compatible fallback when the doctor has no active branches or a legacy branch has no configured hours. No specialty screen, dashboard, signing identity, secrets, APK or deployment was changed.
- Verification passed: Admin migration validation run [51316288707](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51316288707) completed successfully, including PostgreSQL 16 migration application, authenticated branch CRUD/schedule checks, invalid schedule rejection, required branch selection, closed weekday rejection, 09:00 opening-time calculation, branch daily-capacity enforcement, family booking, Flutter analyze and widget tests. Sehati API checks run [51316288708](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51316288708) passed. Android source check run [51316080652](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51316080652) passed Flutter analyze, widget tests and Java/Kotlin compilation without packaging an APK; the Flutter source was unchanged by the later workflow-only corrections.

 
## Medical files camera and replacement update (pending CI verification)
 
- Ported the legacy medical-file capture flow into Flutter using the maintained `image_picker` camera API while preserving the existing document/file picker and owner selection.
- Added a safe replacement path: upload and complete the new object first, then attempt deletion of the previous record; if cleanup fails, the UI reports the partial outcome instead of claiming full replacement.
- Added the Android CAMERA permission to both generated-runner workflows and included it in manifest contract assertions. No storage provider or server behavior was fabricated.
- Status: **جزئي — implementation committed; Flutter analyze/tests and generated Android manifest compilation must pass in GitHub Actions before this flow can be marked migrated.** Live camera behavior and storage-provider behavior still require a physical device and configured storage.


## Medical-file camera and replacement CI verification (2026-12-26)

- The camera capture and safe replacement implementation was committed before the inspected main head. The Android source-check workflow completed successfully on main head `db3177a974e8e500d144f7730c085b056d466c01`: run [51942580396](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51942580396) passed YAML validation, generated Android runner/manifest checks, dependency installation, Flutter analyze, widget tests, and generated Android Java/Kotlin compilation.
- PostgreSQL/API migration validation on the same main head passed: run [51942580350](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/51942580350) passed Flutter analyze/tests and PostgreSQL 16 migrations/API integration checks.
- Therefore the previous statement that analyzer/tests/generated manifest compilation were still pending is superseded for CI. The camera and replacement flow remains **جزئي** until camera capture, actual storage upload/delete behavior, permission prompts and replacement failure recovery are exercised on a physical device with configured storage.
- No signed APK, production deployment, or real storage operation is claimed by these runs.


## First-run onboarding guide migration (2026-12-26)

- Ported the Kotlin `FirstRunGuide` patient and doctor/clinic steps into `flutter_app/lib/features/onboarding/first_run_guide.dart`.
- The guide is shown after the authenticated session passes the app-lock gate, once per account. The completion/skip state is stored locally using a user-scoped SharedPreferences key; a different account receives its own guide.
- Added widget tests for patient step navigation, skip persistence, returning-user suppression, and doctor/clinic-specific guidance.
- Source commit: `b523b5215ecacd5ab7d13722edfc75887ac48aca`.
- CI evidence on main commit `4bcf0df8a8db06437a5a5f65437c8274d3aa922e`: `flutter analyze` passed and all 45 Flutter widget tests passed in [Admin migration validation run 52000701908](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52000701908); PostgreSQL 16 migrations and authenticated API integration tests also passed in that run. Firestore/Storage emulator security tests passed in [run 52000701932](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52000701932) after pinning the CLI dependency. Android generated-runner/Java/Kotlin compile workflow [run 52000701920](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52000701920) is still running at this audit update.
- Status: **Flutter implementation, analyzer, and widget tests verified**. Real-device accessibility/layout review and Android generated-source compile remain pending.


## Firebase CLI CI dependency pin (2026-12-26)

- Both Firestore emulator/manual verification workflows now pin `firebase-tools@14.21.0` instead of floating `@14`. The floating install repeatedly attempted to fetch the unavailable `eventsource-parser@3.1.2` tarball and failed before tests could run.
- The pinned dependency set installed successfully and Firestore + Storage emulator security tests passed on main in [run 52000701932](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52000701932).
- No production Firestore rules were deployed; the manual workflow continues to state that production publishing requires an explicit owner action.


## Patient home parity batch (2026-12-26)

- Compared the complete Kotlin `PatientHome.kt` behavior with the Flutter `_Dashboard` on `main`.
- Added the same eight featured specialty entry points to the Flutter patient dashboard. Each shortcut opens the existing `DoctorsPage` with the selected specialty; the separate specialty directory screen, design and artwork were not changed.
- Added a horizontally browsable doctor/clinic section backed by `SehatiData.doctors()`. The API filters to active, approved doctors with active subscriptions; each card opens the existing `DoctorDetailPage`. No names, ratings, photos, or other doctor data are fabricated.
- Preserved existing emergency and health-services navigation. Made the dashboard switch row, specialty cards and doctors heading responsive for narrow screens and larger text.
- Added `flutter_app/test/patient_home_dashboard_test.dart` covering all eight featured specialties, doctor section presence, narrow-screen text scaling and navigation to the existing specialty directory.
- Verification on source commit `3f8420a887863d09fcf34d76fd78fce7b59e79b5`: `flutter analyze` passed, all 47 Flutter widget tests passed, and PostgreSQL 16 migrations/API integration tests passed in [Admin migration validation run 52003141689](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52003141689). Android Java/Kotlin source compilation is being checked in [Flutter Android build run 52003141691](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52003141691); do not mark it passed until the workflow completes.
- Status: **جزئي** — dashboard specialties, API-backed doctor cards, inline doctor search, opt-in distance ordering, queue access, and a doctor-to-branch map-directions flow are implemented. Remaining Kotlin-specific home shortcuts still need a complete action-by-action audit. No signed APK, production deployment, or physical-device visual acceptance is claimed.


## Patient home search update (2026-12-26)

- Added an inline patient-home search field. Submitting a query opens `DoctorsPage` with the query prefilled; the directory sends it through the existing authenticated `GET /api/v1/doctors` query parameter.
- Added a widget regression test for home search → directory navigation and query preservation.
- Flutter analyzer and all 48 widget tests passed on code commit `fb30d7fcfcf476276f1ea617840cc8196118f712` (workflow run `52004380352`). PostgreSQL 16 migrations/API integration, Firestore rules, Firebase Functions and Chat Push Worker checks also passed for this commit.
- Android Java/Kotlin source compilation is still running in workflow `52004380396`; no APK build or physical-device verification is claimed.
- The home doctor strip now supports opt-in distance ordering using the primary branch coordinates returned by `GET /api/v1/doctors`; doctors without coordinates remain visible and are not assigned distances. The home queue action opens the existing appointment/queue screen. Clinic directions now opens a real doctor chooser, then the existing branch list, whose route action opens Google Maps. The specialty directory UI/artwork remains unchanged.


## Patient home parity update (2026-12-26)

- Added the inline doctor/clinic/specialty search and preserved the entered query when opening the existing doctor directory.
- Added opt-in nearby sorting to the home doctor strip. Location permission is checked/requested only after the patient taps the nearby button; doctors without coordinates remain visible at the end and are never assigned fabricated distances. Distance labels are shown only when both coordinates exist.
- Restored the Kotlin home shortcuts for queue/appointments and clinic directions. Queue opens the existing appointments page; directions opens the doctor directory so the patient can choose a doctor and branch.
- Tests: `flutter analyze` passed and all 52 Flutter widget/unit tests passed on code commit `cbd7ac5c8383bf56f6fd1c94b4615485adf1db06` (Admin migration run `52005577272`). PostgreSQL 16 migrations/API integration, Firestore rules, Firebase Functions, and Chat Push Worker checks passed.
- Android Java/Kotlin source compilation is still running in Flutter Android check run `52005577270`; no APK build, signing, or physical-device verification is claimed.
- The medical-specialties directory and its artwork were not modified.


## Patient home nearby and service actions (2026-12-26)

- Added `PatientHomeDoctorsSection` with opt-in location permission, distance sorting using doctor primary-branch coordinates returned by the API, truthful distance labels, and a non-location fallback. No location request occurs on initial page load.
- Added a tested clinic-direction chooser: patient selects an API-returned doctor, views active branches, and can open the branch route in Google Maps using its coordinates or address.
- Connected the patient-home queue shortcut to the existing `PatientAppointmentsPage` queue-status flow.
- Added unit/widget tests for distance ordering, missing coordinates, explicit location opt-in, and the clinic chooser. These changes are in code commits `5d1bdc8f05a049503d7ebf8dc62960fff7ffd5c2`, `b081def3670a65fc0151b186df703b1e7f323503`, `5650606ed0dd70ec5010c6c244d67f5af852e06e`, and `0274d53668f713993d7a8b691b2bbc754e9c564f`.
- Latest workflow set for the tested code commit is still running/queued at documentation time; do not treat those checks as passed until GitHub reports completion. Earlier nearby/queue batch on `bc25d790440895b449c6c2760e9d5ac6b7fe3525` passed Android build check, all 50 Flutter tests, PostgreSQL/API integration, Firestore rules, Firebase Functions, Chat Push Worker, and specialty-artwork restoration.
- Remaining work: finish the action-by-action comparison for the other Kotlin home shortcuts and complete physical-device visual verification. No signed APK or production release is claimed.

- Follow-up correction: the `PatientServicesPage` clinic-access item previously opened the generic doctor directory despite promising directions. It now opens `PatientClinicDirectionsPage`, matching the patient-home shortcut. A widget regression test covers the services-hub navigation. The latest source commit containing this correction and test is `a99bbd31b799b82d9756c58bac7c6d6c143e06b8`; its CI workflows were queued at documentation time.


## Patient-home quick-action audit and verified CI — 2026-12-26

- Audited the Kotlin `PatientHome.kt` shortcuts against the Flutter dashboard and `PatientServicesPage` destinations. Flutter has concrete routes for prescriptions (`PatientPrescriptionsPage`), conversations (`ConversationListPage`), favorites (`FavoritesPage`), medication plans and family members (`FamilyAndMedicationPage`), patient health profile (`PatientHealthPage`), family health records (`FamilyHealthProfilePage`), queue/appointments (`PatientAppointmentsPage`), clinic directions (`PatientClinicDirectionsPage` → doctor branches → map), visit preparation (`VisitPreparationPage`) and visit summary (`VisitSummaryPage`). These routes exist; this route audit is not a claim of full feature parity or physical-device acceptance.
- The patient health profile and personal account/contact profile are separate Flutter pages. The services hub exposes health profile; the bottom account tab exposes personal account data.
- Medication plans are saved and scheduled locally before optional API synchronization. Native Android alarms are one-shot and offline-capable by contract tests; exact-alarm/notification permission and OEM behavior still require real-device validation.
- On commit `9a6f75eff2a17dca72cf35cd627192ccad3d77c3`, Flutter analyzer and all **54 widget tests** passed (run [52010050931](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050931)); PostgreSQL 16 migrations/API integration passed in the same run. Firestore rules [52010050948](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050948), Android Java/Kotlin source compilation [52010050874](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050874), Firebase Functions [52010050848](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050848), Chat Push Worker [52010050842](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050842), and specialty artwork restore [52010050890](https://github.com/esraalmasre448-bit/sehati-app/actions/runs/52010050890) also passed.
- The queue-shortcut test emitted a hit-test warning despite passing, so its tap target and destination assertion were hardened in commit `43775fc2fb170be35f770d1890189d7440e45cd8`. CI for that newer commit was queued when this note was written; do not attribute the 54-test result to that test-only follow-up until its own run completes.
- Android workflow compiles Java/Kotlin sources without packaging an APK. No signed APK, upgrade-install test, production deployment, or physical-device visual review is claimed.


## Doctor profile photo parity — 2026-12-27

- Added profile photo selection, preview, removal and save to Flutter `DoctorProfilePage`, matching the legacy `Doctors.kt` profile editor.
- The doctor profile API reads/writes `profile_data.photo`; it validates base64, accepted image signatures (JPEG/PNG/WebP), and a 90 KB decoded-size limit. Patient doctor-directory responses already expose this public photo field.
- Added PostgreSQL/API integration assertions for save/read, patient-directory visibility, malformed payload rejection and removal. Android Flutter analyzer/widget tests and PostgreSQL integration are running on the follow-up commits; do not mark them passed until the final run completes.


## Doctor identity and photo parity — 2026-12-27

- Restored the legacy doctor display-name editor in Flutter. `PUT /api/v1/doctor/profile` updates `users.full_name` and the professional profile together; empty or overlong names are rejected. The authenticated profile read returns the updated name.
- Added bounded doctor photo selection, preview, removal and save. The API validates base64 and JPEG/PNG/WebP signatures and caps decoded bytes at 90 KB in `profile_data.photo`.
- Added the public doctor photo to `/api/v1/doctors`, then wired a reusable `DoctorAvatar` into patient home cards, doctor directory/details, emergency doctors and favorites. Invalid or absent image data falls back to the standard avatar.
- `flutter_app/test/doctor_avatar_test.dart` covers valid base64, malformed data and missing-photo fallback. PostgreSQL/API integration, Flutter analyzer and all widget tests passed on commit `422218b642a3c47241b77e3e600dd2bc028b8927` (run `52014563933`). The display-name UI also passed Flutter analyzer/widget tests on `57c58b8d3e237541c0880e9ef9a79c6c81cf1175` (run `52014696330`); API name/photo round-trip and directory exposure passed PostgreSQL integration on `31fa684484a28d2f16f8874e5e7082c15208831b` (run `52014708655`). Android source compilation for that code is tracked in run `52014708598`; no device test is claimed.

- Extended the shared doctor avatar to the doctor dashboard identity header, appointment booking, and clinic-directions chooser; the doctor profile editor now reuses the same widget. The dashboard header reads the authenticated doctor profile and refreshes after returning from profile editing. Analyzer/widget tests passed for booking on run `52015126991`, clinic directions on `52015199081`, and dashboard header on `52015242534`. The initials fallback and profile-editor reuse passed PostgreSQL/API, Flutter analyzer and widget tests on commit `7d479ef7ac92f1dd537120e72150c8a308daf02e` (run `52015642625`). Android source compilation for this final avatar refinement is running in `52015642604`.


## Android workplace geofencing bridge — 2026-12-27
- Added a generated-runner Android bridge from Flutter to native Play Services geofencing. The Kotlin implementation registers ENTER/EXIT transitions for saved doctor workplaces, restores registrations after boot/package replacement and tracks overlapping geofences.
- The receiver calls the authenticated PostgreSQL presence endpoint with only the workplace ID and `AT_WORK`/`OFFSITE` status. It does not upload raw GPS coordinates or route history.
- Background registration requires Android's `ACCESS_BACKGROUND_LOCATION` grant, reached only after an in-app explanation and the doctor's explicit action to open app settings. Declining leaves foreground monitoring available.
- Native background API credentials use the existing Android Keystore AES-GCM store; Flutter refresh-token rotation synchronizes the limited native credentials. Logout removes registrations and clears those credentials.
- Added CI manifest/native-contract assertions and Android Java/Kotlin compilation. The latest run is pending; do not claim compilation until it completes successfully. No physical-device geofence, reboot, OEM battery, permission-revocation or upgrade-install test is claimed.

- The first Android compile exposed a generated-runner integration omission: the workflow had not copied `WorkplaceGeofenceAuthStore.kt` and had not declared Play Services Location as an app dependency. Both are now included in the workflow; the corrected CI run remains pending, so the geofence bridge is not yet marked build-verified.
