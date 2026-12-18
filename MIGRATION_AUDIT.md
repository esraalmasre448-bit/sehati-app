# MIGRATION_AUDIT — Kotlin to Flutter

Baseline checked: `main` (Kotlin) against `migration/ios-flutter-bootstrap` (Flutter).
Audit rule: a Flutter screen or route is marked **جزئي** unless its complete user flow, persistence, authorization, error handling and platform behavior are verified. File-name similarity alone is not feature parity.

## Kotlin source inventory (53 files)

| Kotlin source | Flutter counterpart / evidence | Status |
|---|---|---|
| Account.kt | auth/account flows | جزئي — audit individual profile/settings flows |
| Admin.kt | features/admin/admin_dashboard_page.dart; server routes/admin.js | جزئي — doctor review only |
| AdminPayment.kt | no complete admin payment/QR screen or API | ناقص |
| AdminPlus.kt | admin_dashboard_page.dart | جزئي — subscription creation only |
| AdminTools.kt | no complete tools/audit/settings equivalent | ناقص |
| AppLock.kt | no verified equivalent | ناقص |
| AuthScreen.kt | features/auth | جزئي — registration/login exists; full parity unverified |
| Booking.kt | patient appointment_booking_page.dart; server appointments.js | جزئي |
| Booking2.kt | patient appointment booking | جزئي — compare alternate booking rules |
| ClinicBranches.kt | doctor_branches_page.dart; doctor routes | جزئي |
| DevCard.kt | branding developer credit | جزئي — no full developer card/dashboard parity |
| DoctorAnalytics.kt | doctor_analytics_page.dart; doctor analytics API | جزئي |
| DoctorHome.kt | doctor_dashboard_page.dart | جزئي |
| DoctorProfileUi.kt | doctor_profile_page.dart; doctor routes | جزئي |
| DoctorSearchUi.kt | patient patient_pages.dart / DoctorsPage | جزئي |
| DoctorSharedHealthProfile.kt | doctor_patient_files_page.dart; medical-files routes | جزئي — sharing/consent audit required |
| DoctorWorkplaceGeofencing.kt | no verified background geofencing equivalent | ناقص |
| DoctorWorkplacePermissionGate.kt | no verified equivalent | ناقص |
| Doctors.kt | patient patient_pages.dart; doctor API | جزئي |
| Emergency.kt | patient emergency_page.dart | جزئي — emergency contacts/actions need parity test |
| FamilyProfiles.kt | patient family_health_profile_page.dart | جزئي |
| Home.kt | main.dart / patient dashboard | جزئي |
| MainActivity.kt | Flutter Android runner generated in workflow | جزئي — Android build exists; iOS runner generated in CI only |
| MedicationPlans.kt | patient family_medication_page.dart | جزئي |
| MedicationReminderScheduler.kt | local notification dependencies present | جزئي — scheduling, reboot, permissions and iOS behavior need device tests |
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
| Privacy.kt | no verified full privacy controls equivalent | ناقص |
| PushNotifications.kt | server stores device tokens/notifications; no verified FCM/APNs delivery | ناقص |
| QueueBooking.kt | patient queue status + doctor queue APIs/UI | جزئي |
| Renewal.kt | no renewal request/payment verification workflow | ناقص |
| SehatiTheme.kt | main.dart theme | جزئي — specialty page now has the requested light-purple visual structure; app-wide theme parity remains |
| Settings.kt | doctor profile/settings and auth | جزئي — full patient/doctor/developer settings audit required |
| SpecIcons.kt | specialty_catalog.dart + original sp_*.png restored in build | جزئي — generated 12-icon 3D PNG set exists in the working session but is not yet committed as app assets; app currently uses restored original sp_*.png files |
| Specialties.kt | specialty_catalog.dart contains 83 entries | جزئي — 83-item catalog, ordered featured specialties, Arabic-normalized search, live appointment-backed popular filter, location-backed nearby filter, pediatric filter, unread badge, horizontal 3-column cards and five-tab navigation are implemented; CI/device verification pending |
| ToothIcon.kt | specialty asset/fallback icon | جزئي |
| UiRefresh.kt | refresh patterns in pages | جزئي — full refresh lifecycle unverified |
| Validate.kt | scattered form validation | جزئي — centralized parity unverified |
| WorkDays.kt | doctor profile/branch workdays | جزئي — full schedule and availability flow unverified |

## High-priority gaps confirmed from current Flutter/server source

1. **Specialty discovery UI:** catalog contains exactly 83 entries and existing Arabic aliases; current DoctorsPage still uses a dark-blue/grouped layout, not the requested light-purple 3-column card design. Required 12-item default order, working chips, real unread badge and bottom navigation are not all implemented.
2. **Specialty assets:** build restores original `sp_*.png` files from Kotlin and `icons.zip`; the requested 12 new 3D transparent PNG illustrations are not present as dedicated generated assets.
3. **Doctor/clinic:** dashboard includes pending booking requests with accept/reject actions, queue, branches, analytics, profile and clinical actions. A dedicated new-request screen is now implemented; complete clinic availability/schedule parity and doctor logo remain incomplete. Doctor-issued prescriptions now have a list and doctor-only hide action.
4. **Patient:** family profiles, health profile, prescriptions, medication, emergency, files, visit preparation/summary, favorites, notifications, conversations and appointments have Flutter counterparts. Prescription hiding is now one-sided: patient deletion only sets patient_deleted_at and doctor deletion only sets doctor_deleted_at, with migration 010 and separate API/UI actions. Other CRUD, sharing and authorization flows still need full parity tests.
5. **Notifications/audio:** server creates notification rows for bookings/status changes, but actual FCM/APNs delivery is not verified. Booking/acceptance/new-request audio cues are not verified or implemented as a complete flow.
6. **Admin/developer:** current admin page/API only supports doctor listing/status and subscription creation. Payment/QR verification, renewal queue, audit/history, settings, notification management and complete developer account management are missing.
7. **Backend:** added migration 009 with all 83 catalog specialties, migration 010 for one-sided prescription hiding, a sequential migration runner, Docker Compose services for private Postgres/API/Caddy, reverse-proxy trust, backup script, admin-promotion CLI and smoke script. These are repository changes only: deployment to Sham Cloud has not been run or verified. The API still needs production security, storage, delivery and operational review.
8. **iOS:** Flutter source is shared, but iOS runner is generated by a macOS workflow. Signed IPA workflow requires Apple distribution certificate, provisioning profile, Team ID and API URL secrets. No successful IPA/TestFlight installation is evidenced by this audit.
9. **Upgrade compatibility:** Android workflow preserves `applicationId=com.sehati.app`, restores the fixed signing key from the existing secrets, sets `versionCode=GITHUB_RUN_NUMBER`, and now sets the installed display name to `طريق صحتي`. Final signature continuity and APK installation over the old app must still be verified from the successful release artifact/device install.

## Build evidence boundary

A previously successful signed APK run was recorded for baseline commit `a1f850e140daf1adf1bd83b800c6fd54d58b43aa`. That is not evidence that later review changes, this audit, or the final migration build passed. Only the exact workflow run and artifact tied to the final branch commit can certify the final APK.
