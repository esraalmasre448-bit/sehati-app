ALTER TABLE sehati.doctor_profiles
  ADD COLUMN provider_type varchar(16) NOT NULL DEFAULT 'doctor'
  CHECK (provider_type IN ('doctor','clinic'));

CREATE INDEX IF NOT EXISTS doctor_profiles_provider_type_idx
  ON sehati.doctor_profiles(provider_type);
