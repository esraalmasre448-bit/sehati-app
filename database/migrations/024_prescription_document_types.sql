BEGIN;
ALTER TABLE sehati.prescriptions
  ADD COLUMN kind varchar(12) NOT NULL DEFAULT 'rx',
  ADD COLUMN document_text text;
ALTER TABLE sehati.prescriptions
  ADD CONSTRAINT prescriptions_kind_check CHECK (kind IN ('rx','lab'));
CREATE INDEX prescriptions_appointment_idx
  ON sehati.prescriptions(appointment_id,issued_at DESC);
INSERT INTO sehati.schema_migrations(version)
VALUES ('024_prescription_document_types')
ON CONFLICT DO NOTHING;
COMMIT;
