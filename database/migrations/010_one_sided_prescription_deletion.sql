BEGIN;
ALTER TABLE sehati.prescriptions
  ADD COLUMN IF NOT EXISTS patient_deleted_at timestamptz,
  ADD COLUMN IF NOT EXISTS doctor_deleted_at timestamptz;
CREATE INDEX IF NOT EXISTS prescriptions_patient_visible_idx
  ON sehati.prescriptions(patient_id,issued_at DESC) WHERE patient_deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS prescriptions_doctor_visible_idx
  ON sehati.prescriptions(doctor_id,issued_at DESC) WHERE doctor_deleted_at IS NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('010_one_sided_prescription_deletion')
ON CONFLICT(version) DO NOTHING;
COMMIT;
