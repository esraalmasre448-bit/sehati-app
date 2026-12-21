-- Guarantee at most one primary clinic branch per doctor.
BEGIN;
CREATE UNIQUE INDEX IF NOT EXISTS doctor_branches_one_primary_idx
  ON sehati.doctor_branches(doctor_id) WHERE is_primary=true;
INSERT INTO sehati.schema_migrations(version) VALUES ('006_unique_primary_doctor_branch')
ON CONFLICT(version) DO NOTHING;
COMMIT;
