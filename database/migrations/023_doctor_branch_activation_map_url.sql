ALTER TABLE sehati.doctor_branches
  ADD COLUMN is_active boolean NOT NULL DEFAULT true,
  ADD COLUMN map_url text;
