#!/bin/sh
set -eu

. /usr/local/lib/backup/lib.sh

require_env APP_DATA_DIR
sync_dir_sqlite /live/calibre-config "/staging/${APP_DATA_DIR}/config" --exclude='*.log'
sync_dir_sqlite /live/calibre-books "/staging/${APP_DATA_DIR}/books"
