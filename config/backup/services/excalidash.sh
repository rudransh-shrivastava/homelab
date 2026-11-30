#!/bin/sh
# ExcaliDash keeps accounts, drawings, version history, uploaded images, and
# generated signing secrets under /app/prisma. Restore with the backend
# stopped: replacing a live SQLite database is unsafe.

excalidash_dump() {
    sync_dir_sqlite /live/excalidash "$STAGE/excalidash"
}

excalidash_restore() {
    restore_dir "$RESTORE_DIR/excalidash" /live/excalidash 1001:1001
    # restore_dir keeps the existing target owner; bind-mount dirs on a fresh
    # host may be root-owned, so force the backend runtime UID/GID.
    chown -R 1001:1001 /live/excalidash
}
