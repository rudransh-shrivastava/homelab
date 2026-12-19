#!/bin/sh
# POSIX sh (busybox ash) only.

log()  { echo "[backup] $(date -u +%Y-%m-%dT%H:%M:%SZ) $*"; }
warn() { echo "[backup] $(date -u +%Y-%m-%dT%H:%M:%SZ) WARNING: $*" >&2; }
die()  { echo "[backup] $(date -u +%Y-%m-%dT%H:%M:%SZ) FATAL: $*" >&2; exit 1; }

require_env() {
    local v val
    for v in "$@"; do
        eval "val=\${$v:-}"
        [ -n "$val" ] || die "required env variable ${v} is not set"
    done
}

# .backup instead of a raw cp: consistent copy of a live (WAL) database.
sqlite_dump() {
    local _src="$1" _dst="$2"
    [ -f "$_src" ] || die "sqlite source not found: ${_src}"
    mkdir -p "$(dirname "$_dst")"
    rm -f "$_dst"
    sqlite3 "$_src" ".backup '${_dst}'"
    [ -s "$_dst" ] || die "sqlite dump is empty: ${_dst}"
    [ "$(sqlite3 "$_dst" 'PRAGMA integrity_check;')" = "ok" ] \
        || die "integrity check failed: ${_dst}"
}

sync_dir() {
    local _src="$1" _dst="$2"
    shift 2
    [ -d "$_src" ] || die "source directory not found: ${_src}"
    mkdir -p "$_dst"
    rsync -a --delete "$@" "$_src/" "$_dst/"
}

# like sync_dir, but sqlite files are dumped via sqlite_dump instead of
# raw-copied
sync_dir_sqlite() {
    local _src="$1" _dst="$2" _dbs _rel
    shift 2
    sync_dir "$_src" "$_dst" \
        --exclude='*.db' --exclude='*.sqlite' --exclude='*.sqlite3' \
        --exclude='*-wal' --exclude='*-shm' "$@"
    # no pipeline: die() inside the loop must exit the whole service dump
    _dbs="$(cd "$_src" 2>/dev/null && find . -type f \
        \( -name '*.db' -o -name '*.sqlite' -o -name '*.sqlite3' \) \
        -print)" || die "cannot list ${_src}"
    [ -n "$_dbs" ] || return 0
    while IFS= read -r _rel; do
        sqlite_dump "$_src/${_rel#./}" "$_dst/${_rel#./}"
    done <<EOF
$_dbs
EOF
}

# --delete removes live files missing from the backup; the excluded paths
# are regenerable. Ownership of an existing live dir is preserved.
restore_dir() {
    local _src="$1" _dst="$2" _owner="$3"
    shift 3
    [ -d "$_src" ] || die "restore source not found: ${_src}"
    if [ -d "$_dst" ]; then
        _owner="$(stat -c '%u:%g' "$_dst")"
    else
        mkdir -p "$_dst"
    fi
    rsync -a --delete "$@" "$_src/" "$_dst/"
    chown -R "$_owner" "$_dst"
    log "restored ${_dst} (owner ${_owner})"
}

# restore a single file (for database-only backups). Removes the old WAL/SHM
# sidecars so SQLite cannot replay them over the restored database.
restore_file() {
    local _src="$1" _dst="$2" _owner="$3"
    [ -f "$_src" ] || die "restore source not found: ${_src}"
    mkdir -p "$(dirname "$_dst")"
    cp "$_src" "$_dst"
    chown "$_owner" "$_dst"
    chmod 640 "$_dst"
    rm -f "${_dst}-wal" "${_dst}-shm"
    log "restored ${_dst} (owner ${_owner})"
}
