#!/bin/sh
set -eu

. /usr/local/lib/backup/lib.sh

require_env RESTORE_DATA_DIR
restore_dir "$RESTORE_DATA_DIR" /live/pocket-id 65532:65532
