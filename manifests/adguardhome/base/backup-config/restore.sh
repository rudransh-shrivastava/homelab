#!/bin/sh
set -eu

: "${RESTORE_DATA_DIR:?}"

[ -d "$RESTORE_DATA_DIR" ] || {
  echo "missing ${RESTORE_DATA_DIR}" >&2
  exit 1
}

mkdir -p /live/adguardhome
rsync -a --delete "$RESTORE_DATA_DIR/" /live/adguardhome/
chown -R 0:0 /live/adguardhome
