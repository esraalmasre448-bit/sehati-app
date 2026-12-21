# Sehati database setup

## Target
PostgreSQL 15 or newer. The schema is kept in the `sehati` namespace and is designed for the Sham Cloud API server to connect to it. It does **not** create a server, database user, network rule, or public endpoint.

## Install
1. Create an empty PostgreSQL database on your server.
2. Upload `001_initial_sehati_schema.sql` to the server.
3. Run: `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f 001_initial_sehati_schema.sql`
4. Configure the API process with a private `DATABASE_URL`; never put credentials in the mobile app or Git repository.
5. Keep PostgreSQL reachable only from the API server/private network. Require TLS for remote connections and take automated encrypted backups.

## Important implementation rules
- Authenticate users in the API; store only strong password hashes (Argon2id recommended). Never store plaintext passwords.
- The API must enforce role and ownership checks on every query. A patient must never read another patient's health data; doctors may access only records permitted by an appointment/consent workflow; admin access must be audited.
- Use database transactions and row locks for appointment queue allocation. The `daily_queues` row is the serialization point; do not calculate queue numbers in the client.
- Store refresh-token hashes, rotate tokens, revoke token families on reuse, and expire them.
- Use private object storage for medical files; store object keys in `medical_files`, not public permanent URLs.
- Keep health data out of application logs and audit metadata unless strictly required.
- Do not delete the legacy Firebase project or data as part of this database setup.

## Migration from the current app
This is a new schema baseline, not a Firebase data import. Preserve every old Firebase document ID in the matching `legacy_id` column during a later controlled migration. Map Firebase UID to `users.legacy_id`, doctor document IDs to `doctor_profiles.legacy_doctor_id`, and document IDs for appointments, prescriptions, family members, medication plans, conversations, and messages to their corresponding `legacy_id`. Reconcile counts and sample records before switching production traffic.

## Current limitations
The original Kotlin Android application still uses Firebase. The new Flutter migration client uses the REST API on its isolated migration branch, but the Flutter branch has not been merged or deployed and no Firebase data import has been completed. Preserve the existing Firebase project and data until migration parity, reconciliation, and cutover are explicitly verified. The API contract is in `docs/SEHATI_API_CONTRACT.md`; endpoint handlers and integration tests must be completed against this schema before calling the app server-ready.
