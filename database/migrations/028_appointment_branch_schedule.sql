ALTER TABLE sehati.appointments
  ADD COLUMN branch_id uuid REFERENCES sehati.doctor_branches(id) ON DELETE SET NULL;

CREATE INDEX appointments_branch_date_status_idx
  ON sehati.appointments(branch_id, appointment_date, status)
  WHERE branch_id IS NOT NULL;
