BEGIN;
CREATE TABLE IF NOT EXISTS sehati.patient_favorites (
  patient_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  doctor_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(patient_id,doctor_id),
  CHECK(patient_id <> doctor_id)
);
CREATE INDEX IF NOT EXISTS patient_favorites_doctor_idx
  ON sehati.patient_favorites(doctor_id,created_at DESC);
INSERT INTO sehati.schema_migrations(version) VALUES ('018_patient_favorites')
ON CONFLICT(version) DO NOTHING;
COMMIT;
