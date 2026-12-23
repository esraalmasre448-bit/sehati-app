BEGIN;

CREATE TABLE sehati.notification_push_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES sehati.users(id) ON DELETE CASCADE,
  instance varchar(80) NOT NULL,
  endpoint text NOT NULL,
  p256dh varchar(160) NOT NULL,
  auth_secret varchar(160) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT notification_push_instance_nonempty CHECK (length(trim(instance)) > 0),
  CONSTRAINT notification_push_endpoint_https CHECK (endpoint LIKE 'https://%'),
  CONSTRAINT notification_push_endpoint_unique UNIQUE (endpoint),
  CONSTRAINT notification_push_user_instance_unique UNIQUE (user_id, instance)
);

CREATE INDEX notification_push_subscriptions_user_idx
  ON sehati.notification_push_subscriptions(user_id);

INSERT INTO sehati.schema_migrations(version)
VALUES ('027_unifiedpush_subscriptions') ON CONFLICT DO NOTHING;
COMMIT;
