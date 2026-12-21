-- One primary health profile per patient account.
BEGIN;
CREATE UNIQUE INDEX IF NOT EXISTS health_profiles_one_primary_per_owner_idx
  ON sehati.health_profiles(owner_user_id)
  WHERE family_member_id IS NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('002_health_profile_unique')
ON CONFLICT(version) DO NOTHING;
COMMIT;
