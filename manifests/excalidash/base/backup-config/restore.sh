#!/bin/sh
set -eu

: "${RESTORE_DATA_DIR:?}"

[ -d "$RESTORE_DATA_DIR" ] || {
  echo "missing ${RESTORE_DATA_DIR}" >&2
  exit 1
}

mkdir -p /live/excalidash
rsync -a --delete "$RESTORE_DATA_DIR/" /live/excalidash/
chown -R 1001:1001 /live/excalidash
