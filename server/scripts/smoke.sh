#!/usr/bin/env sh
# Post-deploy smoke test. Run from the compose project directory.
set -eu
BASE="${SEHATI_API_BASE_URL:-https://sehati-sy-api.duckdns.org}"

fail() { echo "SMOKE_FAIL [$1] $2" >&2; exit 1; }
db_query() { docker compose exec -T db psql -U sehati -d sehati -Atc "$1"; }

# 1. API health through the public HTTPS endpoint
body="$(curl --fail --silent --show-error "$BASE/healthz")" \
  || fail healthz "cannot reach $BASE/healthz"
echo "$body" | grep -q '"status":"ok"' \
  || fail healthz "unexpected response: $body"

# 2. PostgreSQL must not be published to the host
published="$(docker compose port db 5432 2>/dev/null || true)"
case "$published" in
  ""|":0"|"0.0.0.0:0"|"[::]:0") ;;
  *) fail db_not_published "PostgreSQL is published on $published" ;;
esac

# 3. Exactly 83 active specialties
active="$(db_query "SELECT count(*) FROM sehati.specialties WHERE is_active")" \
  || fail specialties_query "psql query failed"
[ "$active" = "83" ] || fail specialties_count "active specialties = $active, expected 83"

# 4. No duplicate active specialty names (Arabic-normalized)
dups="$(db_query "SELECT count(*) FROM (SELECT 1 FROM sehati.specialties WHERE is_active GROUP BY replace(translate(name_ar,'أإآةى','اااهي'),' ','') HAVING count(*)>1) d")" \
  || fail specialties_dups_query "psql query failed"
[ "$dups" = "0" ] || fail specialties_duplicates "$dups duplicate active specialty names"

# 5. No doctor linked to an inactive specialty
orphans="$(db_query "SELECT count(*) FROM sehati.doctor_profiles dp JOIN sehati.specialties s ON s.id=dp.specialty_id WHERE NOT s.is_active")" \
  || fail doctor_links_query "psql query failed"
[ "$orphans" = "0" ] || fail doctor_links "$orphans doctors linked to inactive specialties"

echo "SMOKE_OK healthz=ok postgres_not_published=yes active_specialties=$active duplicates=0 inactive_links=0"
