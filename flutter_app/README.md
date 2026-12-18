# طريق صحتي — Flutter Android/iOS client migration

This is an isolated migration branch. It is not merged into the original Kotlin Android production baseline and is not yet a store-ready release.

## Implemented client workflows
- Arabic-first RTL Material 3 interface.
- API login/registration, secure access and rotating refresh token storage.
- Patient profile and health record, doctor directory/specialties, appointments, prescriptions.
- Family member profiles, family health records, medication plans, and daily local medication reminders.
- Patient/doctor conversations, notifications, doctor favorites, and visit summaries.
- Doctor profile, clinic branches, appointment queue controls, date-filtered appointment analytics, prescription writing, and visit summary entry.
- Admin doctor approval and subscription activation interface.
- Private medical document upload/download using short-lived S3-compatible signed URLs and explicit, revocable per-file patient consent for doctor access.
- Firebase SDK dependencies removed from this Flutter client; legacy Kotlin Android/Firebase sources remain unchanged.

## Runtime configuration
Inject the API URL at build time using `SEHATI_API_BASE_URL`. Release builds require HTTPS.

Development Android emulator:
```sh
flutter run --dart-define=SEHATI_API_BASE_URL=http://10.0.2.2:8080
```

Release Android:
```sh
flutter build apk --release --dart-define=SEHATI_API_BASE_URL=https://YOUR_API_HOST
```

Never place PostgreSQL credentials, JWT secrets, SMTP passwords, S3 keys, or signing keys in Flutter source or build arguments.

## Required server configuration
- PostgreSQL migrations 001–007 applied.
- HTTPS API host and production CORS allowlist.
- SMTP credentials for password recovery.
- Private S3-compatible bucket credentials for medical files.
- Object storage CORS must allow signed PUT requests from the production app origins.
- Admin account must be provisioned securely by an operator; public signup cannot create admins.

## Remaining before production
- Push delivery to Android/iOS requires an approved provider and credentials; the app currently reads in-app notifications from the API.
- Payment provider integration and payment reconciliation require the provider selected for the Syrian market.
- Messaging currently refreshes from the API; realtime delivery is not yet enabled.
- Malware scanning, backup/restore drills, data retention and privacy review for uploaded medical files.
- Complete feature parity review against every original Kotlin screen, including biometrics/app lock, emergency workflows, geofencing, clinic analytics, and advanced admin tools.
- Validate local notification behavior across Android/iOS devices and OS permission settings.
- PostgreSQL load/security tests, full end-to-end testing, migration/import validation, and production monitoring.
- Android signing and iOS signing/distribution setup. iOS release signing requires the project owner's Apple Developer account.

The existing Kotlin Android app and Firebase configuration remain untouched until the migration is validated and explicitly approved for cutover.
