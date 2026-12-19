#!/bin/sh
set -eu

. /usr/local/lib/backup/lib.sh

require_env APP_DATA_DIR
sync_dir /live/adguardhome "/staging/${APP_DATA_DIR}"
