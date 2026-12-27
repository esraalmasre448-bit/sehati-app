-- Preserve access for accounts that predate mandatory API email verification.
-- New registrations remain unverified until the one-time code is confirmed.
BEGIN;
UPDATE sehati.users
SET email_verified_at=COALESCE(email_verified_at,created_at)
WHERE email IS NOT NULL AND deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS email_verification_codes_user_created_idx
  ON sehati.email_verification_codes(user_id,created_at DESC);

INSERT INTO sehati.schema_migrations(version) VALUES ('029_email_verification_flow')
ON CONFLICT(version) DO NOTHING;
COMMIT;
