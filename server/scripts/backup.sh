#!/usr/bin/env sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"
mkdir -p backups
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
TARGET="backups/sehati-${STAMP}.sql.gz"
docker compose exec -T db pg_dump -U sehati -d sehati | gzip -9 > "$TARGET"
test -s "$TARGET"
find backups -type f -name 'sehati-*.sql.gz' -mtime +14 -delete
printf 'Backup created: %s\n' "$TARGET"
