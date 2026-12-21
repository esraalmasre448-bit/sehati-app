BEGIN;
CREATE TABLE sehati.notification_push_deliveries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  notification_id uuid NOT NULL REFERENCES sehati.notifications(id) ON DELETE CASCADE,
  device_token_id uuid NOT NULL REFERENCES sehati.device_tokens(id) ON DELETE CASCADE,
  status varchar(16) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','processing','sent','failed')),
  attempts integer NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  next_attempt_at timestamptz NOT NULL DEFAULT now(),
  locked_at timestamptz,
  sent_at timestamptz,
  last_error varchar(160),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (notification_id, device_token_id)
);
CREATE INDEX notification_push_deliveries_pending_idx
  ON sehati.notification_push_deliveries(status, next_attempt_at, created_at);
CREATE OR REPLACE FUNCTION sehati.enqueue_notification_push_deliveries()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO sehati.notification_push_deliveries(notification_id, device_token_id)
  SELECT NEW.id, dt.id FROM sehati.device_tokens dt WHERE dt.user_id = NEW.user_id
  ON CONFLICT (notification_id, device_token_id) DO NOTHING;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS notifications_enqueue_push ON sehati.notifications;
CREATE TRIGGER notifications_enqueue_push AFTER INSERT ON sehati.notifications
FOR EACH ROW EXECUTE FUNCTION sehati.enqueue_notification_push_deliveries();
INSERT INTO sehati.schema_migrations(version)
VALUES ('025_push_notification_outbox') ON CONFLICT DO NOTHING;
COMMIT;
