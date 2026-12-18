#!/usr/bin/env sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"
mkdir -p backups
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
RAW="backups/.sehati-${STAMP}.sql"
TARGET="backups/sehati-${STAMP}.sql.gz"
trap 'rm -f "$RAW"' EXIT HUP INT TERM
docker compose exec -T db pg_dump -U sehati -d sehati > "$RAW"
test -s "$RAW"
gzip -9 -c "$RAW" > "$TARGET"
rm -f "$RAW"
test -s "$TARGET"
find backups -type f -name 'sehati-*.sql.gz' -mtime +14 -delete
printf 'Backup created: %s\n' "$TARGET"
