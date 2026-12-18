#!/bin/sh
set -eu

: "${RESTORE_DATA_DIR:?}"
: "${PAPERLESS_DB_HOST:?}"
: "${PAPERLESS_DB_USER:?}"
: "${PAPERLESS_DB_NAME:?}"
: "${PAPERLESS_DB_PASSWORD:?}"

[ -f "${RESTORE_DATA_DIR}/db.sql.gz" ] || {
  echo "missing ${RESTORE_DATA_DIR}/db.sql.gz" >&2
  exit 1
}
[ -d "${RESTORE_DATA_DIR}/media" ] || {
  echo "missing ${RESTORE_DATA_DIR}/media" >&2
  exit 1
}

export PGPASSWORD="$PAPERLESS_DB_PASSWORD"
psql -h "$PAPERLESS_DB_HOST" -p 5432 -U "$PAPERLESS_DB_USER" -d postgres \
  -v ON_ERROR_STOP=1 \
  -c "DROP DATABASE IF EXISTS ${PAPERLESS_DB_NAME} WITH (FORCE);" \
  -c "CREATE DATABASE ${PAPERLESS_DB_NAME} OWNER ${PAPERLESS_DB_USER};"

tmp_dump=/tmp/restore-db.sql
gunzip -c "${RESTORE_DATA_DIR}/db.sql.gz" > "$tmp_dump"
psql -h "$PAPERLESS_DB_HOST" -p 5432 -U "$PAPERLESS_DB_USER" \
  -d "$PAPERLESS_DB_NAME" -v ON_ERROR_STOP=1 -f "$tmp_dump"
rm -f "$tmp_dump"

rsync -a --delete "${RESTORE_DATA_DIR}/media/" /live/paperless-media/
chown -R 1000:1000 /live/paperless-media

rm -rf /live/paperless-data/index
