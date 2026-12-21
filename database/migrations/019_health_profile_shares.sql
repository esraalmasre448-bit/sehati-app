BEGIN;
CREATE TABLE IF NOT EXISTS sehati.health_profile_shares (
 patient_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
 doctor_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
 granted_at timestamptz NOT NULL DEFAULT now(),
 expires_at timestamptz NOT NULL,
 revoked_at timestamptz,
 PRIMARY KEY(patient_id,doctor_id),
 CHECK(patient_id <> doctor_id),
 CHECK(expires_at > granted_at)
);
CREATE INDEX IF NOT EXISTS health_profile_shares_doctor_idx
 ON sehati.health_profile_shares(doctor_id,expires_at) WHERE revoked_at IS NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('019_health_profile_shares')
ON CONFLICT(version) DO NOTHING;
COMMIT;
