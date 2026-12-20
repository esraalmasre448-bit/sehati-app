# Sehati API server (starter)

This folder contains the first PostgreSQL-backed API service. It is not yet a production-complete backend.

## Local validation
- Node.js 20+
- PostgreSQL 15+
- Apply `../database/migrations/001_initial_sehati_schema.sql`, then `../database/migrations/002_health_profile_unique.sql`, then `../database/migrations/003_seed_arabic_specialties.sql`, then `../database/migrations/004_password_reset_codes.sql`, then `../database/migrations/005_medical_file_uploads.sql`, then `../database/migrations/006_unique_primary_doctor_branch.sql`, then `../database/migrations/007_unique_family_health_profile.sql`, then `../database/migrations/008_medical_file_shares.sql`
- Copy `.env.example` to a private environment file and set a unique `JWT_ACCESS_SECRET` (32+ random bytes) and private `DATABASE_URL`.
- From this directory: `npm install`, then `npm run check`, then `npm start`.

Do not commit real environment files, passwords, database URLs, JWT secrets, SMTP credentials, or signing keys. Bind PostgreSQL to a private interface and permit access only from the API host.

## Implemented in this starter
- Health check: `GET /healthz`
- Authentication: `POST /api/v1/auth/register`, `POST /login`, `GET /me`, `POST /logout`
- Approved doctor directory and specialties: `GET /api/v1/doctors`, `GET /api/v1/specialties`
- Patient profile: `GET/PUT /api/v1/patients/me/profile`
- Family: `GET/POST /api/v1/family-members`, `DELETE /api/v1/family-members/:id`
- Medication plans: `GET/POST /api/v1/medication-plans`, `PATCH/DELETE /api/v1/medication-plans/:id`
- Health profile: `GET/PUT /api/v1/health-profile`\n- Prescriptions: `GET /api/v1/prescriptions` (patient-owned records only)\n- Appointments: `POST /api/v1/appointments`, `GET /api/v1/appointments`, `GET /api/v1/doctor/appointments`, `PATCH /api/v1/doctor/appointments/:id/status`, `PATCH /api/v1/appointments/:id/cancel`\n- Queues: `GET /api/v1/doctor/queues?date=YYYY-MM-DD`, `POST /api/v1/doctor/queues/next`, `GET /api/v1/appointments/:id/queue-status`\n- Doctor profile and analytics: `GET/PUT /api/v1/doctor/profile`, `GET /api/v1/doctor/analytics`\n- Doctor prescriptions: `POST /api/v1/doctor/prescriptions`, clinic branches `GET/POST/PUT/DELETE /api/v1/doctor/branches` and public listing `GET /api/v1/doctors/:id/branches`\n- Admin: `GET /api/v1/admin/doctors`, `PATCH /api/v1/admin/doctors/:id/approval`, `POST /api/v1/admin/doctors/:id/subscription`

## Not production-ready yet
- Admin users must be provisioned securely by an operator directly in PostgreSQL; public registration cannot create admin accounts.\n- Password reset uses one-time hashed codes and requires SMTP configuration. Email verification and push delivery still need provider-backed implementation.
- Implemented in the API: refresh-token rotation and replay detection, patient and doctor profiles, family health profiles, medication plans, appointments and queues, prescriptions, visit summaries, messaging, notifications, favorites, admin doctor approval and subscriptions, clinic branches and analytics, and consent-based medical-file sharing. Remaining production work includes email verification, a real push provider, a Syrian-market payment provider and reconciliation, malware scanning, comprehensive audit coverage, and full end-to-end/load/security testing.
- Booking and doctor approval/subscription checks are server-side, but concurrency, time-zone, and end-to-end integration tests still need to run against a real PostgreSQL instance.
- Mobile screens still include Firebase calls. Do not remove Firebase packages or switch production traffic until each feature has an API repository, tests, and a verified migration plan.


## Private object storage
Configure the S3-compatible bucket before enabling medical file uploads:
- `S3_REGION`, `S3_BUCKET`, `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY`
- Optional `S3_ENDPOINT` and `S3_FORCE_PATH_STYLE=true` for compatible providers.
- The bucket must be private, enforce TLS, and have CORS allowing the production app origins to PUT signed uploads. Never expose bucket credentials to the mobile app.
- Upload URLs expire after five minutes; download URLs expire after two minutes. Pending upload records expire after ten minutes. Configure a lifecycle policy to clean abandoned objects under `medical-files/`.
- Files are limited to 20 MB and PDF/JPEG/PNG/WebP/DICOM MIME types. The API verifies object size and MIME type before adding a file to the medical record. Patients must explicitly share each file with a doctor; shares can be revoked and expire after 30 days.


## Deployment status
The API is a deployable Node.js service but has not been deployed to the production Sham Cloud account. A Docker image recipe and provider checklist are in `Dockerfile` and `DEPLOYMENT_SHAMCLOUD.md`. A successful CI run against temporary PostgreSQL is not a production deployment or a substitute for backup/restore and security validation.


## Server push notifications

The central API stores in-app notifications in PostgreSQL. Migration
`025_push_notification_outbox.sql` adds a transactional per-device delivery
outbox: each new notification is queued for the recipient's registered devices
by a database trigger. The API dispatcher retries transient FCM failures with
bounded exponential backoff and removes tokens that Firebase reports as
unregistered. Removing a device token also removes its pending delivery rows.

To enable delivery, set `PUSH_ENABLED=true`, `FCM_PROJECT_ID`, and
`FCM_SERVICE_ACCOUNT_JSON` in the server's runtime environment. The service
account must belong to that Firebase project and have permission to send FCM
messages. Keep the JSON credential only in the server's secret environment;
never commit it. With these values absent, in-app notifications and outbox
records continue to work, but no external push request is made.

Android devices register their FCM registration token with
`POST /api/v1/device-tokens` using `platform: "android"`; iOS devices use
`platform: "ios"`. Logout should call `DELETE /api/v1/device-tokens` before
clearing the session. APNs delivery is routed by FCM: the iOS app must be
registered in the same Firebase project, and a valid APNs authentication key
or certificate must be configured in Firebase Console. The server does not
store APNs private keys or contact APNs directly.

CI verifies token ownership, cross-account denial, transactional outbox
creation, and API behavior against PostgreSQL 16. Live provider delivery still
requires valid Firebase credentials and a real registered device.
