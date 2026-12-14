-- Short-lived, single-use password reset codes.
BEGIN;
CREATE TABLE IF NOT EXISTS sehati.password_reset_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  code_hash char(64) NOT NULL,
  expires_at timestamptz NOT NULL,
  attempts smallint NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 5),
  used_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS password_reset_codes_user_idx
  ON sehati.password_reset_codes(user_id,created_at DESC);
INSERT INTO sehati.schema_migrations(version) VALUES ('004_password_reset_codes')
ON CONFLICT(version) DO NOTHING;
COMMIT;
