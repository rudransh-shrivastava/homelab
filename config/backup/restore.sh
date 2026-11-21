#!/bin/sh
set -eu

LIB=/usr/local/lib/backup
. "$LIB/lib.sh"

RESTORE_DIR="${RESTORE_DIR:-/restore}"

# restic restore recreates the full snapshot path below the target
if [ -d "$RESTORE_DIR/backups/current" ]; then
    RESTORE_DIR="$RESTORE_DIR/backups/current"
fi

if [ "$#" -gt 0 ]; then
    services="$*"
else
    services="${BACKUP_SERVICES:-}"
fi

[ -n "$services" ] || die "no services given and BACKUP_SERVICES is empty"
[ -d "$RESTORE_DIR" ] || die "${RESTORE_DIR} does not exist; fetch a snapshot first"
[ -n "$(ls -A "$RESTORE_DIR" 2>/dev/null)" ] \
    || die "${RESTORE_DIR} is empty; fetch a snapshot first"

log "restore source: ${RESTORE_DIR}"
log "services: ${services}"
log "make sure the matching app containers are STOPPED before continuing"

if [ "${RESTORE_ASSUME_YES:-}" != "1" ]; then
    printf '[restore] continue? [y/N] '
    if ! read -r answer; then
        answer=""
    fi
    case "$answer" in
        y|Y*) ;;
        *) die "aborted" ;;
    esac
fi

FAILED=""
for svc in $services; do
    svc_file="$LIB/services/${svc}.sh"
    fn="$(printf '%s' "$svc" | sed 's/-/_/g')_restore"
    if [ ! -f "$svc_file" ]; then
        warn "no service script for '${svc}'"
        FAILED="${FAILED} ${svc}"
        continue
    fi
    if [ ! -d "$RESTORE_DIR/${svc}" ]; then
        warn "no '${svc}' data in ${RESTORE_DIR} — skipping"
        continue
    fi
    log "${svc}: restoring"
    if ( . "$svc_file" && "$fn" ); then
        log "${svc}: restored"
    else
        warn "${svc}: FAILED"
        FAILED="${FAILED} ${svc}"
    fi
done

log "meta (.env, git revision) is in ${RESTORE_DIR}/meta — apply manually"

if [ -n "$FAILED" ]; then
    die "restore finished with failures:${FAILED}"
fi
log "restore finished; start everything again with: docker compose up -d"
