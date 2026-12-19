BEGIN;
CREATE TABLE IF NOT EXISTS sehati.appointment_revenue (
 appointment_id uuid PRIMARY KEY REFERENCES sehati.appointments(id) ON DELETE CASCADE,
 doctor_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
 amount numeric(14,2) NOT NULL CHECK(amount > 0 AND amount <= 100000000000),
 currency varchar(3) NOT NULL CHECK(currency IN ('SYP','EUR','USD')),
 recorded_at timestamptz NOT NULL DEFAULT now(),
 recorded_by uuid NOT NULL REFERENCES sehati.users(id)
);
CREATE INDEX IF NOT EXISTS appointment_revenue_doctor_date_idx
 ON sehati.appointment_revenue(doctor_id,recorded_at DESC);
INSERT INTO sehati.schema_migrations(version) VALUES ('021_appointment_revenue')
ON CONFLICT(version) DO NOTHING;
COMMIT;
