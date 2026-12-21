-- Pending object-storage uploads are finalized only after the object is verified.
BEGIN;
CREATE TABLE IF NOT EXISTS sehati.medical_file_uploads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_user_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  family_member_id uuid REFERENCES sehati.family_members(id) ON DELETE SET NULL,
  uploaded_by uuid NOT NULL REFERENCES sehati.users(id),
  storage_key text NOT NULL UNIQUE,
  original_name varchar(255) NOT NULL,
  mime_type varchar(120) NOT NULL,
  size_bytes bigint NOT NULL CHECK(size_bytes BETWEEN 1 AND 20971520),
  category varchar(40),
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS medical_file_uploads_owner_idx
  ON sehati.medical_file_uploads(owner_user_id,expires_at);
INSERT INTO sehati.schema_migrations(version) VALUES ('005_medical_file_uploads')
ON CONFLICT(version) DO NOTHING;
COMMIT;
