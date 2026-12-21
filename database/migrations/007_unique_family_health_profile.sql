-- One health profile per family member.
BEGIN;
CREATE UNIQUE INDEX IF NOT EXISTS health_profiles_one_per_family_member_idx
  ON sehati.health_profiles(family_member_id) WHERE family_member_id IS NOT NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('007_unique_family_health_profile')
ON CONFLICT(version) DO NOTHING;
COMMIT;
