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
- Admin users must be provisioned securely by an operator directly in PostgreSQL; public registration cannot create admin accounts.\n- Password reset and registration email verification use one-time hashed codes with expiry, attempt limits and resend throttling; both require SMTP configuration. Migration 029 preserves access for existing accounts while new registrations must verify their email before login. Foreground notification streaming is handled directly by the central API.
- Implemented in the API: refresh-token rotation and replay detection, patient and doctor profiles, family health profiles, medication plans, appointments and queues, prescriptions, visit summaries, messaging, notifications, favorites, admin doctor approval and subscriptions, clinic branches and analytics, and consent-based medical-file sharing. Remaining production work includes email verification, reliable OS-level background push transport, a Syrian-market payment provider and reconciliation, malware scanning, comprehensive audit coverage, and full end-to-end/load/security testing.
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


## Central server notifications

All application notifications are created and stored by the Sehati API in PostgreSQL.
Migration `026_server_notification_stream.sql` removes the earlier FCM delivery
outbox/device-token dependency and adds a PostgreSQL notification event trigger.
The API listens to PostgreSQL notifications and exposes authenticated
`GET /api/v1/notifications/stream` as a Server-Sent Events (SSE) stream. Clients
can reconnect and recover missed events from `GET /api/v1/notifications`.

This implementation does not use Firebase or FCM. Live SSE delivery works while
the app maintains an active network connection (normally while foregrounded).
SSE cannot wake an app that the operating system has suspended or force-stopped.
Reliable remote system notifications while an app is terminated require the
platform push transport; iOS uses Apple's APNs directly, while Android requires
a supported push transport or accepts best-effort background synchronization.
No background-delivery guarantee is claimed by this server-only stream.

The PostgreSQL 16 integration workflow verifies that a newly inserted
notification reaches the authenticated SSE subscriber. No push-provider
credentials, Firebase project, or device token is required.


## Android background notifications (UnifiedPush)

The API sends encrypted Web Push payloads to authenticated UnifiedPush subscriptions. Android clients use the official Flutter `unifiedpush` connector and a user-selected distributor such as the ntfy Android app. The existing authenticated SSE stream remains the foreground live-update path. No Firebase Cloud Messaging integration is used by this delivery path.

Configure these private API environment variables before enabling delivery:
- `UNIFIEDPUSH_VAPID_SUBJECT` (a verified `mailto:` contact or HTTPS origin)
- `UNIFIEDPUSH_VAPID_PUBLIC_KEY`
- `UNIFIEDPUSH_VAPID_PRIVATE_KEY` (secret; never commit it or expose it to the mobile app)

Generate a VAPID key pair in a trusted environment with `npx web-push generate-vapid-keys --json`, then store the returned public/private keys in the API host's secret manager. If any value is missing, delivery remains disabled and the API health response reports `notificationPush.configured=false`; the foreground SSE stream continues to work. Apply migration `027_unifiedpush_subscriptions.sql` before deploying this code.

Push payloads contain only the notification identifier. The app retrieves the authenticated notification details from the API and displays a generic lock-screen alert to avoid exposing medical content. Endpoint URLs are treated as capability secrets and checked for HTTPS and non-public DNS targets before registration and dispatch. Android background delivery requires a compatible distributor installed and configured by the user; Android force-stop, device restrictions, distributor availability, and network outages can still prevent delivery. The current official Flutter connector targets Android/Linux, not iOS.
