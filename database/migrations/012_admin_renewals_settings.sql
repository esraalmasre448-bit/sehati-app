-- Admin renewal requests and editable public contact/developer settings.
BEGIN;
CREATE TABLE IF NOT EXISTS sehati.renewal_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE RESTRICT,
  months integer NOT NULL CHECK (months IN (1,3,6,12)),
  amount_declared numeric(12,2) NOT NULL CHECK (amount_declared >= 0),
  currency char(3) NOT NULL DEFAULT 'SYP' CHECK (currency ~ '^[A-Z]{3}$'),
  status varchar(16) NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','confirmed','rejected')),
  note varchar(1000),
  decided_by uuid REFERENCES sehati.users(id) ON DELETE SET NULL,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((status='pending' AND decided_at IS NULL) OR
         (status IN ('confirmed','rejected') AND decided_at IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS renewal_requests_status_created_idx
  ON sehati.renewal_requests(status,created_at DESC);
CREATE INDEX IF NOT EXISTS renewal_requests_doctor_created_idx
  ON sehati.renewal_requests(doctor_id,created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS renewal_requests_one_pending_per_doctor_idx
  ON sehati.renewal_requests(doctor_id) WHERE status='pending';
CREATE TABLE IF NOT EXISTS sehati.app_settings (
  key varchar(100) PRIMARY KEY,
  value jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_by uuid REFERENCES sehati.users(id) ON DELETE SET NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO sehati.schema_migrations(version)
VALUES ('012_admin_renewals_settings') ON CONFLICT(version) DO NOTHING;
COMMIT;
