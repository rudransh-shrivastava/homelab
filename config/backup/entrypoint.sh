#!/bin/sh
set -eu

if [ -n "${TZ:-}" ] && [ -f "/usr/share/zoneinfo/${TZ}" ]; then
    ln -snf "/usr/share/zoneinfo/${TZ}" /etc/localtime
fi

# crond does not pass the container environment to jobs; backup.sh sources this.
export -p > /usr/local/lib/backup/env.sh

case "${1:-cron}" in
    cron)
        if [ -z "${BACKUP_TIME:-}" ]; then
            echo "[backup-entrypoint] BACKUP_TIME unset, defaulting to '30 4 * * *'" >&2
            BACKUP_TIME="30 4 * * *"
        fi
        echo "[backup-entrypoint] schedule: '${BACKUP_TIME}'"
        echo "[backup-entrypoint] services: ${BACKUP_SERVICES:-<none configured>}"
        # /proc/1/fd/1 is the container's stdout (crond becomes PID 1).
        printf '%s /usr/local/bin/backup.sh >> /proc/1/fd/1 2>&1\n' \
            "$BACKUP_TIME" | crontab -
        exec crond -f -L /dev/stdout
        ;;
    backup)
        exec /usr/local/bin/backup.sh
        ;;
    *)
        exec "$@"
        ;;
esac
