-- Doctor brand path and explicit booking availability. No files are uploaded here.
BEGIN;
ALTER TABLE sehati.doctor_profiles
  ADD COLUMN IF NOT EXISTS logo_path text,
  ADD COLUMN IF NOT EXISTS is_available boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS availability_updated_at timestamptz;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='doctor_profiles_logo_path_internal_check' AND conrelid='sehati.doctor_profiles'::regclass) THEN
    ALTER TABLE sehati.doctor_profiles ADD CONSTRAINT doctor_profiles_logo_path_internal_check
      CHECK (logo_path IS NULL OR (logo_path !~* '^https?://' AND logo_path !~ '(^|/)\.\.(/|$)' AND position(chr(92) in logo_path)=0));
  END IF;
END $$;
INSERT INTO sehati.schema_migrations(version) VALUES ('013_doctor_profile_availability') ON CONFLICT(version) DO NOTHING;
COMMIT;
