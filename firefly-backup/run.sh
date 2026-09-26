#!/bin/sh
set -eu

echo "[backup] interval=${BACKUP_INTERVAL}s keep=${KEEP_DAYS}d remote=${RCLONE_REMOTE}"

while true; do
    if /usr/local/bin/backup.sh; then
        echo "[backup] completed"
    else
        echo "[backup] FAILED (retrying next interval)"
    fi
    sleep "${BACKUP_INTERVAL:-86400}"
done
