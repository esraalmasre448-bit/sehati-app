-- Initial Arabic specialty catalog for Sehati.
BEGIN;
INSERT INTO sehati.specialties(name_ar,name_en,icon_key,sort_order,is_active) VALUES
 ('طب عام','General Practice','medical-services',1,true),
 ('طب الأطفال','Pediatrics','child-care',2,true),
 ('النسائية والتوليد','Obstetrics and Gynecology','pregnant-woman',3,true),
 ('القلبية','Cardiology','heart-pulse',4,true),
 ('الجلدية','Dermatology','dermatology',5,true),
 ('العظمية','Orthopedics','bone',6,true),
 ('العيون','Ophthalmology','eye',7,true),
 ('الأنف والأذن والحنجرة','ENT','ear',8,true),
 ('الأعصاب','Neurology','brain',9,true),
 ('الهضمية','Gastroenterology','stomach',10,true),
 ('الأسنان','Dentistry','tooth',11,true),
 ('الجراحة','Surgery','scalpel',12,true)
ON CONFLICT(name_ar) DO UPDATE SET
 name_en=EXCLUDED.name_en,icon_key=EXCLUDED.icon_key,sort_order=EXCLUDED.sort_order,is_active=true;
INSERT INTO sehati.schema_migrations(version) VALUES ('003_seed_arabic_specialties')
ON CONFLICT(version) DO NOTHING;
COMMIT;
