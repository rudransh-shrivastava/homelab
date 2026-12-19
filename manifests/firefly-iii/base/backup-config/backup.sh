#!/bin/sh
set -eu

: "${APP_DATA_DIR:?}"
: "${FIREFLY_DB_HOST:?}"
: "${FIREFLY_DB_USER:?}"
: "${FIREFLY_DB_NAME:?}"
: "${FIREFLY_DB_PASSWORD:?}"

dst="/staging/${APP_DATA_DIR}"
mkdir -p "$dst"

export MYSQL_PWD="$FIREFLY_DB_PASSWORD"
mariadb-dump \
  -h "$FIREFLY_DB_HOST" -P 3306 \
  -u "$FIREFLY_DB_USER" \
  --single-transaction --quick --routines --triggers \
  "$FIREFLY_DB_NAME" > "$dst/db.sql"
gzip -f "$dst/db.sql"
gzip -t "$dst/db.sql.gz"
zcat "$dst/db.sql.gz" | tail -n 5 | grep -q 'Dump completed' || {
  echo "firefly-iii db dump is missing its completion marker" >&2
  exit 1
}

mkdir -p "$dst/upload"
rsync -a --delete /live/firefly-upload/ "$dst/upload/"
