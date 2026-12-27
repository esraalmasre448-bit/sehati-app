# Sehati API contract

Server host is intentionally unset until the Sham Cloud instance is created.
Configure builds with --dart-define=SEHATI_API_BASE_URL=https://YOUR_HOST.
All routes are prefixed with /api/v1 and use UTF-8 JSON.
Authenticated requests use Authorization: Bearer <access-token>.
Errors: {"error":"CODE","message":"Arabic message","details":{}}.
Dates are ISO-8601 UTC. Server-side authorization is authoritative.

## Authentication
- POST /auth/register
- POST /auth/login
- POST /auth/logout
- POST /auth/refresh
- POST /auth/forgot-password
- GET /auth/me

## Patient
- GET/PUT /patients/me/profile
- GET /patients/me/export — patient-only JSON snapshot of server-held profile, health, family, medication, appointment, prescription, favorite, medical-file metadata, consent, conversation, visit-summary and notification data; private/no-store. Binary file contents are excluded by the API; the Flutter client adds account-scoped offline medication plans, dose history, visit drafts and preparation checklist state to the saved JSON file.
- GET/POST /family-members
- GET/PUT/DELETE /family-members/{id}
- GET/POST /health-profiles
- GET/PUT /health-profiles/me
- GET /doctors?query=&specialty=&city=&page=
- GET /doctors/{id}
- GET /specialties
- GET/POST /appointments
- GET /appointments/{id}
- POST /appointments/{id}/cancel
- GET /prescriptions
- GET /prescriptions/{id}
- GET/POST /medication-plans
- PATCH/DELETE /medication-plans/{id}

## Doctor and clinic
- GET /doctor/dashboard
- GET /doctor/appointments
- PATCH /doctor/appointments/{id}/status
- GET/PUT /doctor/profile
- GET/POST/PUT/DELETE /doctor/branches
- GET /doctor/analytics
- GET /doctor/subscription

## Messaging and notifications
- GET/POST /conversations
- GET/POST /conversations/{id}/messages
- POST /devices/push-tokens
- GET /notifications
- PATCH /notifications/{id}/read

## Administration and files
- GET /admin/dashboard
- GET/POST/PATCH /admin/doctors
- GET/POST/PATCH /admin/subscriptions
- GET/POST /admin/payments
- POST /uploads/presign
- DELETE /account

## Mandatory server protections
- Role-based access for patient, doctor, clinic, and admin.
- Enforce doctor approval and active subscription on every protected API call.
- Transactional and idempotent appointment/queue operations.
- Password hashing, refresh-token rotation, rate limits, validation, audit logs, TLS, backups.
- Never expose one patient's records to another account without explicit authorization.

## Migration status
The Flutter screens currently still call Firebase. This document and shared API client are foundation work only; feature repositories and screens must be migrated and tested before Firebase dependencies are removed.

## Implemented PostgreSQL API additions
- `GET/PUT /api/v1/health-profile`: primary patient health profile, owner-scoped.
- `GET /api/v1/prescriptions`: patient-owned prescriptions with their medicine items.
- `GET/POST/DELETE /api/v1/family-members`: patient-owned family records.
- `GET/POST/PATCH/DELETE /api/v1/medication-plans`: patient-owned medication plans.
- `POST /api/v1/appointments`: transactional booking with doctor approval/subscription checks and serialized daily queue.
- `GET /api/v1/doctor/appointments` and `PATCH /api/v1/doctor/appointments/:id/status`: doctor-owned appointment management.
- Apply database migration `002_health_profile_unique.sql` after the initial schema to enforce one primary health profile per patient.


## Additional implemented endpoints
- `GET/PUT /api/v1/doctor/profile` — authenticated doctor profile, specialty and schedule.
- `POST /api/v1/doctor/prescriptions` — creates a prescription and medicine items transactionally for an existing patient.
- `GET /api/v1/admin/doctors` — admin-only doctor approval queue.
- `PATCH /api/v1/admin/doctors/:id/approval` — admin-only approval state transition.
- `POST /api/v1/admin/doctors/:id/subscription` — admin-only subscription activation.
- Admin accounts are not self-registerable and must be provisioned securely by an operator.


## Sessions and account recovery
- `POST /api/v1/auth/refresh` rotates a single-use refresh token and issues a new short-lived access token.
- `POST /api/v1/auth/forgot-password` emails a one-time code when SMTP is configured.
- `POST /api/v1/auth/reset-password` validates the code, changes the password, and revokes existing sessions.

## Patient and doctor communication
- `GET/POST /api/v1/conversations`, `GET/POST /api/v1/conversations/:id/messages` are participant-scoped.
- `GET /api/v1/notifications`, `PATCH /api/v1/notifications/:id/read` are user-scoped.
- Appointment creation/status changes, messages, and prescriptions create in-app notification records.
- `GET/POST/DELETE /api/v1/favorites` is patient-only.
- `GET /api/v1/visit-summaries` and `POST /api/v1/doctor/appointments/:id/summary` are participant/doctor scoped.
- `PATCH /api/v1/appointments/:id/cancel` lets a patient cancel their pending or confirmed appointment.

## Family, branches, and medical files
- `GET/PUT /api/v1/family-members/:id/health-profile` stores a health profile for a family member owned by the authenticated patient.
- Medication plans may be assigned to an owned family member and require a 24-hour `HH:mm` reminder time.
- `GET/POST/PUT/DELETE /api/v1/doctor/branches` manages a doctor's clinic locations; the API enforces a single primary branch.
- Medical files use private S3-compatible signed uploads/downloads. The API verifies MIME type and size before finalizing file metadata; doctor access requires explicit per-file patient consent, an approved doctor, active subscription, and an eligible appointment; consent can be revoked and expires after 30 days.

## Release and provider dependencies
- SMTP is required for password recovery.
- Private S3-compatible object storage is required for medical files.
- Push delivery and payment processing are intentionally not simulated: they require a chosen provider and credentials.


## Appointment queues
- `GET /api/v1/doctor/queues?date=YYYY-MM-DD` returns the authenticated doctor's queue for a date.
- `POST /api/v1/doctor/queues/next` advances the current queue to the next confirmed appointment and notifies the patient.
- `GET /api/v1/appointments/:id/queue-status` returns the patient's queue number, current number, and confirmed patients ahead.


- `GET /api/v1/medical-files/eligible-doctors`, `GET /api/v1/medical-files/:id/shares`, `POST /api/v1/medical-files/:id/share/:doctorId`, and `DELETE /api/v1/medical-files/:id/share/:doctorId` manage explicit patient consent for individual files.


- `GET /api/v1/doctor/analytics?from=YYYY-MM-DD&to=YYYY-MM-DD` returns date-filtered appointment counts for an approved doctor with an active subscription.

- Clinic branch schedules are stored per branch as enabled ISO weekdays, opening/closing hours, slot duration and daily capacity. Patient booking uses `POST /api/v1/appointments` with the selected `branchId`; when active branches exist, branch selection is mandatory. The server validates branch ownership/activation and the selected date's branch hours/capacity transactionally. Appointments retain `branch_id` and branch name/address snapshots. Legacy doctors without active branches and legacy branches with an empty schedule continue to use doctor-wide hours.
