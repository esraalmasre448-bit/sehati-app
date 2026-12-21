-- Merge the 10 legacy specialties seeded by 003 into the canonical 83-specialty catalog (009).
-- Doctors are re-linked first; legacy rows are deactivated, never deleted.
-- The whole migration aborts (rolls back) if any final invariant is violated.
BEGIN;

CREATE TEMP TABLE _spec_map(legacy text PRIMARY KEY, canonical text NOT NULL) ON COMMIT DROP;
INSERT INTO _spec_map(legacy, canonical) VALUES
  ('النسائية والتوليد', 'نسائية وتوليد'),
  ('القلبية', 'قلبية'),
  ('الجلدية', 'جلدية'),
  ('العظمية', 'عظمية ومفاصل'),
  ('العيون', 'طب العيون'),
  ('الأنف والأذن والحنجرة', 'أنف وأذن وحنجرة'),
  ('الأعصاب', 'أعصاب'),
  ('الهضمية', 'جهاز هضمي'),
  ('الأسنان', 'طب الأسنان'),
  ('الجراحة', 'جراحة عامة');

DO $$
DECLARE missing text;
BEGIN
  SELECT string_agg(m.canonical, ', ') INTO missing
  FROM _spec_map m
  LEFT JOIN sehati.specialties c ON c.name_ar = m.canonical
  WHERE c.id IS NULL;
  IF missing IS NOT NULL THEN
    RAISE EXCEPTION 'MIGRATION_011_ABORT: canonical specialties missing: %', missing;
  END IF;
END $$;

UPDATE sehati.doctor_profiles dp
SET specialty_id = c.id, updated_at = now()
FROM _spec_map m
JOIN sehati.specialties l ON l.name_ar = m.legacy
JOIN sehati.specialties c ON c.name_ar = m.canonical
WHERE dp.specialty_id = l.id;

UPDATE sehati.specialties SET is_active = false
WHERE name_ar IN (SELECT legacy FROM _spec_map);

DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM sehati.specialties WHERE is_active;
  IF n <> 83 THEN
    RAISE EXCEPTION 'MIGRATION_011_ABORT: active specialties = %, expected 83', n;
  END IF;

  SELECT count(*) INTO n FROM (
    SELECT replace(translate(name_ar, 'أإآةى', 'اااهي'), ' ', '') AS k
    FROM sehati.specialties WHERE is_active GROUP BY 1 HAVING count(*) > 1) d;
  IF n <> 0 THEN
    RAISE EXCEPTION 'MIGRATION_011_ABORT: % duplicate active specialty names after normalization', n;
  END IF;

  SELECT count(*) INTO n FROM sehati.doctor_profiles dp
  JOIN sehati.specialties s ON s.id = dp.specialty_id WHERE NOT s.is_active;
  IF n <> 0 THEN
    RAISE EXCEPTION 'MIGRATION_011_ABORT: % doctors still linked to an inactive specialty', n;
  END IF;
END $$;

INSERT INTO sehati.schema_migrations(version) VALUES ('011_merge_legacy_specialties')
ON CONFLICT(version) DO NOTHING;
COMMIT;