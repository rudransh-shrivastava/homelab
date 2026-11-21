#!/bin/sh
# thumbnails and the search index are regenerable and not backed up

paperless_ngx_dump() {
    require_env PAPERLESS_DB_PASSWORD
    dst="$STAGE/paperless-ngx"
    mkdir -p "$dst"

    log "paperless-ngx: dumping database"
    PGPASSWORD="$PAPERLESS_DB_PASSWORD" pg_dump \
        -h "${PAPERLESS_DB_HOST:-paperless-ngx-db}" -p "${PAPERLESS_DB_PORT:-5432}" \
        -U "${PAPERLESS_DB_USER:-paperless}" "${PAPERLESS_DB_NAME:-paperless}" \
        > "$dst/db.sql"
    gzip "$dst/db.sql"
    gzip -t "$dst/db.sql.gz"

    log "paperless-ngx: syncing media"
    sync_dir /live/paperless-media "$dst/media" --exclude='thumbnails'
}

paperless_ngx_restore() {
    require_env PAPERLESS_DB_PASSWORD
    src="$RESTORE_DIR/paperless-ngx"
    # word-splitting of the client flags is intentional
    db="-h ${PAPERLESS_DB_HOST:-paperless-ngx-db} -p ${PAPERLESS_DB_PORT:-5432} -U ${PAPERLESS_DB_USER:-paperless}"

    export PGPASSWORD="$PAPERLESS_DB_PASSWORD"
    log "paperless-ngx: recreating database"
    psql $db -d postgres \
        -c "DROP DATABASE IF EXISTS ${PAPERLESS_DB_NAME:-paperless};" \
        -c "CREATE DATABASE ${PAPERLESS_DB_NAME:-paperless} OWNER ${PAPERLESS_DB_USER:-paperless};"

    log "paperless-ngx: importing database"
    gunzip -c "$src/db.sql.gz" | psql $db -d "${PAPERLESS_DB_NAME:-paperless}" -v ON_ERROR_STOP=1

    restore_dir "$src/media" /live/paperless-media 1000:1000
}
