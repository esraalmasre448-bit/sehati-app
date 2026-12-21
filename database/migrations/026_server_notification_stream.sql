BEGIN;

-- Retire the earlier Firebase Cloud Messaging delivery design completely.
DROP TRIGGER IF EXISTS notifications_enqueue_push ON sehati.notifications;
DROP FUNCTION IF EXISTS sehati.enqueue_notification_push_deliveries();
DROP TABLE IF EXISTS sehati.notification_push_deliveries;
DROP TABLE IF EXISTS sehati.device_tokens;

-- Notify connected API instances without putting notification content in NOTIFY.
CREATE OR REPLACE FUNCTION sehati.publish_notification_event()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_notify(
    'sehati_notification',
    json_build_object('userId', NEW.user_id::text, 'notificationId', NEW.id::text)::text
  );
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS notifications_publish_event ON sehati.notifications;
CREATE TRIGGER notifications_publish_event
AFTER INSERT ON sehati.notifications
FOR EACH ROW EXECUTE FUNCTION sehati.publish_notification_event();

INSERT INTO sehati.schema_migrations(version)
VALUES ('026_server_notification_stream') ON CONFLICT DO NOTHING;
COMMIT;
