BEGIN;
ALTER TABLE sehati.users ADD COLUMN IF NOT EXISTS deleted_at timestamptz;
CREATE INDEX IF NOT EXISTS users_deleted_at_idx ON sehati.users(deleted_at) WHERE deleted_at IS NOT NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('016_account_deletion_anonymization')
ON CONFLICT(version) DO NOTHING;
COMMIT;
