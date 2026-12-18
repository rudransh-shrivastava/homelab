#!/bin/sh
set -eu

: "${RESTORE_DATA_DIR:?}"

[ -d "$RESTORE_DATA_DIR" ] || {
  echo "missing ${RESTORE_DATA_DIR}" >&2
  exit 1
}

mkdir -p /live/memos
rsync -a --delete "$RESTORE_DATA_DIR/" /live/memos/
chown -R 10001:10001 /live/memos
