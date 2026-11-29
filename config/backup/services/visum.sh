#!/bin/sh
# Visum keeps dashboards, notebooks, users, organizations and connections in
# visum.db. The database is encrypted at the application level for some fields,
# so restore .env (VISUM_ENCRYPTION_KEY) alongside it. Restore with Visum
# stopped: replacing a live SQLite database is unsafe.

visum_dump() {
    sync_dir_sqlite /live/visum "$STAGE/visum"
}

visum_restore() {
    restore_dir "$RESTORE_DIR/visum" /live/visum 65532:65532
    # restore_dir keeps the existing target owner; bind-mount dirs on a fresh
    # host may be root-owned, so force Visum's runtime UID/GID.
    chown -R 65532:65532 /live/visum
}
