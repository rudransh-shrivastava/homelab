#!/bin/sh
set -eu

: "${APP_DATA_DIR:?}"
: "${PAPERLESS_DB_HOST:?}"
: "${PAPERLESS_DB_USER:?}"
: "${PAPERLESS_DB_NAME:?}"
: "${PAPERLESS_DB_PASSWORD:?}"

dst="/staging/${APP_DATA_DIR}"
mkdir -p "$dst"

PGPASSWORD="$PAPERLESS_DB_PASSWORD" pg_dump \
  -h "$PAPERLESS_DB_HOST" -p 5432 -U "$PAPERLESS_DB_USER" "$PAPERLESS_DB_NAME" \
  > "$dst/db.sql"
gzip -f "$dst/db.sql"
gzip -t "$dst/db.sql.gz"

mkdir -p "$dst/media"
rsync -a --delete --exclude='thumbnails' /live/paperless-media/ "$dst/media/"
