-- Sehati PostgreSQL schema (initial baseline)
-- PostgreSQL 15+. Safe to run once on an empty database.
-- IDs from legacy Firebase documents are retained in legacy_id for migration mapping.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE SCHEMA IF NOT EXISTS sehati;
SET search_path TO sehati, public;

CREATE TABLE IF NOT EXISTS schema_migrations (
  version varchar(64) PRIMARY KEY,
  applied_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160) UNIQUE,
  email varchar(254) UNIQUE,
  phone varchar(32) UNIQUE,
  password_hash text NOT NULL,
  full_name varchar(160) NOT NULL,
  role varchar(20) NOT NULL CHECK (role IN ('patient','doctor','admin')),
  is_active boolean NOT NULL DEFAULT true,
  email_verified_at timestamptz,
  phone_verified_at timestamptz,
  last_login_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS users_role_active_idx ON users(role,is_active);

CREATE TABLE IF NOT EXISTS patient_profiles (
  user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  birth_date date, gender varchar(24), blood_type varchar(8),
  city varchar(100), address text, emergency_phone varchar(32),
  avatar_url text, extra jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS doctor_profiles (
  user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  legacy_doctor_id varchar(160) UNIQUE,
  specialty_id uuid,
  bio text, license_number varchar(120), years_experience integer CHECK(years_experience >= 0),
  approved boolean NOT NULL DEFAULT false, approval_status varchar(24) NOT NULL DEFAULT 'pending'
    CHECK (approval_status IN ('pending','approved','rejected','suspended')),
  city varchar(100), address text, clinic_name varchar(160), consultation_fee numeric(12,2),
  start_hour smallint CHECK(start_hour BETWEEN 0 AND 23),
  end_hour smallint CHECK(end_hour BETWEEN 1 AND 24),
  slot_minutes smallint CHECK(slot_minutes BETWEEN 10 AND 180),
  daily_capacity smallint CHECK(daily_capacity BETWEEN 1 AND 500),
  work_days smallint[] NOT NULL DEFAULT '{}',
  profile_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS specialties (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160) UNIQUE,
  name_ar varchar(160) NOT NULL UNIQUE, name_en varchar(160),
  icon_key varchar(80), sort_order integer NOT NULL DEFAULT 0, is_active boolean NOT NULL DEFAULT true
);
ALTER TABLE doctor_profiles DROP CONSTRAINT IF EXISTS doctor_profiles_specialty_id_fkey;
ALTER TABLE doctor_profiles ADD CONSTRAINT doctor_profiles_specialty_id_fkey
  FOREIGN KEY(specialty_id) REFERENCES specialties(id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS doctor_branches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  legacy_id varchar(160), name varchar(160), city varchar(100) NOT NULL,
  address text NOT NULL, latitude numeric(10,7), longitude numeric(10,7),
  phone varchar(32), is_primary boolean NOT NULL DEFAULT false,
  working_hours jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(doctor_id,legacy_id)
);
CREATE INDEX IF NOT EXISTS doctor_branches_city_idx ON doctor_branches(city);

CREATE TABLE IF NOT EXISTS subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  legacy_id varchar(160) UNIQUE,
  plan_name varchar(100) NOT NULL, status varchar(20) NOT NULL
    CHECK(status IN ('pending','active','expired','cancelled','suspended')),
  starts_at timestamptz, expires_at timestamptz,
  amount numeric(12,2), currency char(3) DEFAULT 'SYP',
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK(expires_at IS NULL OR starts_at IS NULL OR expires_at > starts_at)
);
CREATE INDEX IF NOT EXISTS subscriptions_doctor_status_idx ON subscriptions(doctor_id,status,expires_at);

CREATE TABLE IF NOT EXISTS family_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160), owner_user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  full_name varchar(100) NOT NULL, relation varchar(40) NOT NULL,
  birth_date date, gender varchar(24), notes text,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(owner_user_id,legacy_id)
);
CREATE INDEX IF NOT EXISTS family_members_owner_idx ON family_members(owner_user_id);

CREATE TABLE IF NOT EXISTS health_profiles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160) UNIQUE,
  owner_user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  family_member_id uuid REFERENCES family_members(id) ON DELETE CASCADE,
  blood_type varchar(8), allergies text, chronic_conditions text,
  medical_history text, surgeries text, notes text,
  data jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK(family_member_id IS NULL OR owner_user_id IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS health_profiles_owner_idx ON health_profiles(owner_user_id);

CREATE TABLE IF NOT EXISTS appointments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(200) UNIQUE,
  patient_id uuid NOT NULL REFERENCES users(id),
  doctor_id uuid NOT NULL REFERENCES users(id),
  family_member_id uuid REFERENCES family_members(id) ON DELETE SET NULL,
  appointment_date date NOT NULL, slot_minutes_from_midnight smallint CHECK(slot_minutes_from_midnight BETWEEN 0 AND 1439),
  appointment_time varchar(5), queue_number integer CHECK(queue_number > 0),
  status varchar(20) NOT NULL DEFAULT 'pending'
    CHECK(status IN ('pending','confirmed','cancelled','done','rejected','no_show')),
  visit_type varchar(24) NOT NULL DEFAULT 'consultation'
    CHECK(visit_type IN ('consultation','follow_up','emergency')),
  note varchar(300), follow_up_date date, follow_up_time varchar(5),
  patient_name_snapshot varchar(160), doctor_name_snapshot varchar(160),
  clinic_snapshot varchar(160), address_snapshot text,
  idempotency_key varchar(180), cancellation_reason text,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK(patient_id <> doctor_id),
  UNIQUE(doctor_id,appointment_date,queue_number),
  UNIQUE(patient_id,doctor_id,appointment_date,idempotency_key)
);
CREATE INDEX IF NOT EXISTS appointments_patient_date_idx ON appointments(patient_id,appointment_date DESC);
CREATE INDEX IF NOT EXISTS appointments_doctor_date_status_idx ON appointments(doctor_id,appointment_date,status);
CREATE TABLE IF NOT EXISTS daily_queues (
  doctor_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  queue_date date NOT NULL, last_number integer NOT NULL DEFAULT 0 CHECK(last_number >= 0),
  current_number integer NOT NULL DEFAULT 0 CHECK(current_number >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(doctor_id,queue_date), CHECK(current_number <= last_number)
);

CREATE TABLE IF NOT EXISTS prescriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160) UNIQUE,
  patient_id uuid NOT NULL REFERENCES users(id),
  doctor_id uuid NOT NULL REFERENCES users(id),
  appointment_id uuid REFERENCES appointments(id) ON DELETE SET NULL,
  diagnosis text, instructions text, issued_at timestamptz NOT NULL DEFAULT now(),
  status varchar(20) NOT NULL DEFAULT 'active' CHECK(status IN ('active','completed','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS prescription_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  prescription_id uuid NOT NULL REFERENCES prescriptions(id) ON DELETE CASCADE,
  medicine varchar(160) NOT NULL, dose varchar(100), frequency varchar(100),
  duration varchar(100), instructions text, sort_order integer NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS prescriptions_patient_date_idx ON prescriptions(patient_id,issued_at DESC);

CREATE TABLE IF NOT EXISTS medication_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160) UNIQUE,
  owner_user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  family_member_id uuid REFERENCES family_members(id) ON DELETE SET NULL,
  medicine varchar(100) NOT NULL, dose varchar(80) NOT NULL, time_label varchar(40) NOT NULL,
  active boolean NOT NULL DEFAULT true, archived boolean NOT NULL DEFAULT false,
  start_date date, end_date date, notes text,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  archived_at timestamptz
);
CREATE INDEX IF NOT EXISTS medication_plans_owner_idx ON medication_plans(owner_user_id,active,archived);

CREATE TABLE IF NOT EXISTS conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(180) UNIQUE,
  patient_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  doctor_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  appointment_id uuid REFERENCES appointments(id) ON DELETE SET NULL,
  last_message_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(patient_id,doctor_id,appointment_id), CHECK(patient_id <> doctor_id)
);
CREATE TABLE IF NOT EXISTS messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(180) UNIQUE,
  conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES users(id),
  body text NOT NULL CHECK(length(body) BETWEEN 1 AND 10000),
  message_type varchar(20) NOT NULL DEFAULT 'text' CHECK(message_type IN ('text','image','file','system')),
  attachment_url text, read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS messages_conversation_date_idx ON messages(conversation_id,created_at);

CREATE TABLE IF NOT EXISTS notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title varchar(180) NOT NULL, body text NOT NULL,
  data jsonb NOT NULL DEFAULT '{}'::jsonb, read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS notifications_user_date_idx ON notifications(user_id,created_at DESC);
CREATE TABLE IF NOT EXISTS device_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token text NOT NULL UNIQUE, platform varchar(16) NOT NULL CHECK(platform IN ('android','ios','web')),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS patient_favorites (
  patient_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  doctor_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(patient_id,doctor_id),
  CHECK(patient_id <> doctor_id)
);
CREATE TABLE IF NOT EXISTS medical_files (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  family_member_id uuid REFERENCES family_members(id) ON DELETE SET NULL,
  uploaded_by uuid NOT NULL REFERENCES users(id),
  storage_key text NOT NULL UNIQUE, original_name varchar(255) NOT NULL,
  mime_type varchar(120) NOT NULL, size_bytes bigint NOT NULL CHECK(size_bytes >= 0),
  category varchar(40), created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS visit_summaries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id uuid NOT NULL UNIQUE REFERENCES appointments(id) ON DELETE CASCADE,
  patient_id uuid NOT NULL REFERENCES users(id),
  doctor_id uuid NOT NULL REFERENCES users(id),
  summary text, diagnosis text, recommendations text,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id varchar(160) UNIQUE,
  user_id uuid NOT NULL REFERENCES users(id),
  subscription_id uuid REFERENCES subscriptions(id) ON DELETE SET NULL,
  amount numeric(12,2) NOT NULL CHECK(amount >= 0), currency char(3) NOT NULL DEFAULT 'SYP',
  status varchar(20) NOT NULL CHECK(status IN ('pending','paid','failed','refunded')),
  provider varchar(80), provider_reference varchar(180), paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS refresh_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash text NOT NULL UNIQUE, family_id uuid NOT NULL,
  expires_at timestamptz NOT NULL, revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS refresh_tokens_user_idx ON refresh_tokens(user_id);
CREATE TABLE IF NOT EXISTS email_verification_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code_hash text NOT NULL, expires_at timestamptz NOT NULL,
  attempts smallint NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 5),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS audit_logs (
  id bigserial PRIMARY KEY, actor_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
  action varchar(120) NOT NULL, entity_type varchar(80), entity_id varchar(180),
  ip_address inet, user_agent text, metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS audit_logs_entity_idx ON audit_logs(entity_type,entity_id,created_at DESC);

CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END $$;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['users','patient_profiles','doctor_profiles','doctor_branches','subscriptions',
    'family_members','health_profiles','appointments','prescriptions','medication_plans','visit_summaries',
    'device_tokens'] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated_at ON sehati.%I',t,t);
    EXECUTE format('CREATE TRIGGER trg_%I_updated_at BEFORE UPDATE ON sehati.%I FOR EACH ROW EXECUTE FUNCTION sehati.set_updated_at()',t,t);
  END LOOP;
END $$;
INSERT INTO schema_migrations(version) VALUES ('001_initial_sehati_schema') ON CONFLICT DO NOTHING;
COMMIT;
