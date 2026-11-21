#!/bin/sh
# gdrive.db + client_secrets.json hold the Google Drive library integration

calibre_web_dump() {
    sync_dir_sqlite /live/calibre-config "$STAGE/calibre-web/config" \
        --exclude='*.log'
    sync_dir_sqlite /live/calibre-books "$STAGE/calibre-web/books"
}

calibre_web_restore() {
    restore_dir "$RESTORE_DIR/calibre-web/config" /live/calibre-config 1000:1000
    restore_dir "$RESTORE_DIR/calibre-web/books"  /live/calibre-books  1000:1000
}
