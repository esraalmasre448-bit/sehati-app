BEGIN;
CREATE TABLE IF NOT EXISTS sehati.admin_asset_uploads (
 id uuid PRIMARY KEY,
 uploaded_by uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
 asset_type varchar(32) NOT NULL CHECK(asset_type IN ('payment_qr','developer_photo')),
 storage_key text NOT NULL UNIQUE,
 mime_type varchar(40) NOT NULL CHECK(mime_type IN ('image/jpeg','image/png','image/webp')),
 size_bytes bigint NOT NULL CHECK(size_bytes BETWEEN 1 AND 5242880),
 expires_at timestamptz NOT NULL,
 completed_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS admin_asset_uploads_expiry_idx
 ON sehati.admin_asset_uploads(expires_at) WHERE completed_at IS NULL;
INSERT INTO sehati.schema_migrations(version) VALUES ('020_admin_asset_uploads')
ON CONFLICT(version) DO NOTHING;
COMMIT;
