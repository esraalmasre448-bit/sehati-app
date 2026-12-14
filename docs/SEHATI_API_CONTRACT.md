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
