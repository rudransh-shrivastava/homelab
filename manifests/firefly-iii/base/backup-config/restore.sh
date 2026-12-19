#!/bin/sh
set -eu

: "${RESTORE_DATA_DIR:?}"
: "${FIREFLY_DB_HOST:?}"
: "${FIREFLY_DB_USER:?}"
: "${FIREFLY_DB_NAME:?}"
: "${FIREFLY_DB_PASSWORD:?}"

[ -f "${RESTORE_DATA_DIR}/db.sql.gz" ] || {
  echo "missing ${RESTORE_DATA_DIR}/db.sql.gz" >&2
  exit 1
}
[ -d "${RESTORE_DATA_DIR}/upload" ] || {
  echo "missing ${RESTORE_DATA_DIR}/upload" >&2
  exit 1
}

export MYSQL_PWD="$FIREFLY_DB_PASSWORD"
mariadb -h "$FIREFLY_DB_HOST" -P 3306 -u "$FIREFLY_DB_USER" \
  -e "DROP DATABASE IF EXISTS \`${FIREFLY_DB_NAME}\`; CREATE DATABASE \`${FIREFLY_DB_NAME}\`;"

gunzip -c "${RESTORE_DATA_DIR}/db.sql.gz" \
  | mariadb -h "$FIREFLY_DB_HOST" -P 3306 -u "$FIREFLY_DB_USER" "$FIREFLY_DB_NAME"

mkdir -p /live/firefly-upload
rsync -a --delete "${RESTORE_DATA_DIR}/upload/" /live/firefly-upload/
chown -R 33:33 /live/firefly-upload
