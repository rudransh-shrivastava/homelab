#!/bin/sh
set -eu

. /usr/local/lib/backup/lib.sh

require_env APP_DATA_DIR
sync_dir_sqlite /live/excalidash "/staging/${APP_DATA_DIR}"
