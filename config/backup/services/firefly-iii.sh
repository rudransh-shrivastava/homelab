#!/bin/sh
# the database is encrypted at rest with APP_KEY: restoring needs the
# backed-up .env (staged as meta/env)

firefly_iii_dump() {
    require_env FIREFLY_DB_PASSWORD
    dst="$STAGE/firefly-iii"
    mkdir -p "$dst"

    log "firefly-iii: dumping database"
    mariadb-dump \
        -h "${FIREFLY_DB_HOST:-firefly-iii-db}" -P "${FIREFLY_DB_PORT:-3306}" \
        -u "${FIREFLY_DB_USER:-firefly}" -p"${FIREFLY_DB_PASSWORD}" \
        --single-transaction --quick --routines --triggers \
        "${FIREFLY_DB_NAME:-firefly}" > "$dst/db.sql"
    gzip "$dst/db.sql"
    gzip -t "$dst/db.sql.gz"
    zcat "$dst/db.sql.gz" | tail -n 5 | grep -q 'Dump completed' \
        || die "firefly-iii db dump is missing its completion marker"

    log "firefly-iii: syncing uploads"
    sync_dir /live/firefly-upload "$dst/upload"
}

firefly_iii_restore() {
    require_env FIREFLY_DB_PASSWORD
    src="$RESTORE_DIR/firefly-iii"
    # word-splitting of the client flags is intentional
    db="-h ${FIREFLY_DB_HOST:-firefly-iii-db} -P ${FIREFLY_DB_PORT:-3306} -u ${FIREFLY_DB_USER:-firefly} -p${FIREFLY_DB_PASSWORD}"

    log "firefly-iii: recreating database"
    mariadb $db -e "DROP DATABASE IF EXISTS ${FIREFLY_DB_NAME:-firefly}; CREATE DATABASE ${FIREFLY_DB_NAME:-firefly};"

    log "firefly-iii: importing database"
    gunzip -c "$src/db.sql.gz" | mariadb $db "${FIREFLY_DB_NAME:-firefly}"

    restore_dir "$src/upload" /live/firefly-upload 33:33
}
