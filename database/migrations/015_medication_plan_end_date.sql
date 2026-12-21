BEGIN;
ALTER TABLE sehati.medication_plans
  ADD COLUMN IF NOT EXISTS end_date date;
INSERT INTO sehati.schema_migrations(version) VALUES ('015_medication_plan_end_date')
ON CONFLICT(version) DO NOTHING;
COMMIT;
