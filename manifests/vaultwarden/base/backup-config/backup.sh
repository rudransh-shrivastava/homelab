#!/bin/sh
set -eu

. /usr/local/lib/backup/lib.sh

require_env APP_DATA_DIR
sync_dir_sqlite /live/vaultwarden "/staging/${APP_DATA_DIR}" \
  --exclude='icon_cache' --exclude='tmp'
