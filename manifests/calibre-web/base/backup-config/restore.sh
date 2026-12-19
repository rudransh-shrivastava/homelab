#!/bin/sh
set -eu

: "${RESTORE_DATA_DIR:?}"

[ -d "${RESTORE_DATA_DIR}/config" ] || {
  echo "missing ${RESTORE_DATA_DIR}/config" >&2
  exit 1
}
[ -d "${RESTORE_DATA_DIR}/books" ] || {
  echo "missing ${RESTORE_DATA_DIR}/books" >&2
  exit 1
}

mkdir -p /live/calibre-config /live/calibre-books
rsync -a --delete "${RESTORE_DATA_DIR}/config/" /live/calibre-config/
rsync -a --delete "${RESTORE_DATA_DIR}/books/" /live/calibre-books/
chown -R 1000:1000 /live/calibre-config /live/calibre-books
