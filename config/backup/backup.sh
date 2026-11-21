#!/bin/sh
set -eu

LIB=/usr/local/lib/backup
. "$LIB/lib.sh"

# under crond the container environment is absent; the entrypoint dumped it
[ -f "$LIB/env.sh" ] && . "$LIB/env.sh"

STAGE="${BACKUP_STAGE:-/backups/current}"
case "$STAGE" in /backups/*) ;; *) die "BACKUP_STAGE must be a path under /backups" ;; esac
STAMP="$(date -u +%Y%m%d-%H%M%S)"
RESTIC_HOST="${RESTIC_HOST:-selfhost-docker}"

require_env RESTIC_REPOSITORY RESTIC_PASSWORD

log "run ${STAMP} starting"
log "services: ${BACKUP_SERVICES:-<none configured>}"
log "repository: ${RESTIC_REPOSITORY}"

rm -rf "$STAGE"
mkdir -p "$STAGE"

FAILED=""
for svc in ${BACKUP_SERVICES:-}; do
    svc_file="$LIB/services/${svc}.sh"
    fn="$(printf '%s' "$svc" | sed 's/-/_/g')_dump"
    if [ ! -f "$svc_file" ]; then
        warn "no service script for '${svc}'"
        FAILED="${FAILED} ${svc}"
        continue
    fi
    log "${svc}: dumping"
    # subshell: one failing service cannot kill the run
    if ( . "$svc_file" && "$fn" ); then
        log "${svc}: done"
    else
        warn "${svc}: FAILED"
        FAILED="${FAILED} ${svc}"
    fi
done

if [ -d /src/.git ]; then
    mkdir -p "$STAGE/meta"
    if [ -f /src/.env ]; then
        cp /src/.env "$STAGE/meta/env"
    else
        warn "/src/.env not found; secrets were NOT captured"
    fi
    if [ -f /src/docker-compose.yaml ]; then
        cp /src/docker-compose.yaml "$STAGE/meta/docker-compose.yaml"
    fi
    {
        echo "stamp:    ${STAMP}"
        echo "commit:   $(git -C /src rev-parse HEAD 2>/dev/null || echo unknown)"
        echo "date:     $(git -C /src log -1 --format=%cI 2>/dev/null || echo unknown)"
        echo "subject:  $(git -C /src log -1 --format=%s 2>/dev/null)"
        echo
        echo "modified tracked files (commit these or restore by hand):"
        git -C /src diff --name-only 2>/dev/null || true
        echo
        echo "untracked files (not in any commit):"
        git -C /src ls-files --others --exclude-standard 2>/dev/null || true
    } > "$STAGE/meta/git-info.txt"
else
    warn "/src is not a git checkout; .env and git revision were NOT captured"
fi

restic() { command restic -r "$RESTIC_REPOSITORY" "$@"; }

if ! restic cat config >/dev/null 2>&1; then
    log "repository is uninitialized, running restic init"
    restic init
fi

log "restic: snapshotting ${STAGE}"
restic backup "$STAGE" --host "$RESTIC_HOST" --tag auto

forget_args=""
for kv in "daily:${RESTIC_KEEP_DAILY:-30}" "weekly:${RESTIC_KEEP_WEEKLY:-8}" "monthly:${RESTIC_KEEP_MONTHLY:-6}"; do
    n="${kv#*:}"
    if [ "$n" -gt 0 ] 2>/dev/null; then
        forget_args="${forget_args} --keep-${kv%%:*} ${n}"
    fi
done
log "restic: forgetting expired snapshots${forget_args}"
# word-splitting of the flag list is intentional
restic forget --host "$RESTIC_HOST" $forget_args

if [ "$(date +%u)" = "7" ]; then
    log "restic: weekly prune"
    restic prune
    log "restic: weekly repository check"
    restic check
fi

if [ -z "$FAILED" ]; then
    printf '%s\n' "$STAMP" > /backups/last-success
    log "run ${STAMP}: completed"
else
    warn "run ${STAMP}: completed with FAILED services:${FAILED}"
    exit 1
fi
