-- Explicit, revocable patient consent for each medical file shared with a doctor.
BEGIN;
CREATE TABLE IF NOT EXISTS sehati.medical_file_shares (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  file_id uuid NOT NULL REFERENCES sehati.medical_files(id) ON DELETE CASCADE,
  patient_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  doctor_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  granted_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(file_id,doctor_id)
);
CREATE INDEX IF NOT EXISTS medical_file_shares_doctor_idx
  ON sehati.medical_file_shares(doctor_id,patient_id,expires_at)
  WHERE revoked_at IS NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('008_medical_file_shares')
ON CONFLICT(version) DO NOTHING;
COMMIT;
