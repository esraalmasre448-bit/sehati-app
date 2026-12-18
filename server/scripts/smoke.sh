#!/usr/bin/env sh
set -eu
BASE="${SEHATI_API_BASE_URL:-https://sehati-sy-api.duckdns.org}"
curl --fail --silent --show-error "$BASE/healthz" | grep -q '"status":"ok"'
test -z "$(docker compose port db 5432)"
COUNT="$(docker compose exec -T db psql -U sehati -d sehati -Atc "SELECT count(*) FROM sehati.specialties WHERE is_active=true")"
test "$COUNT" -ge 83
echo "SMOKE_OK healthz=ok active_specialties=$COUNT postgres_not_published=yes"
