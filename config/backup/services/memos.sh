#!/bin/sh
# Memos keeps its SQLite database and uploaded assets under /var/opt/memos.
# Restore with memos stopped: replacing a live SQLite database is unsafe.

memos_dump() {
    sync_dir_sqlite /live/memos "$STAGE/memos"
}

memos_restore() {
    restore_dir "$RESTORE_DIR/memos" /live/memos 10001:10001
    chown -R 10001:10001 /live/memos
}
