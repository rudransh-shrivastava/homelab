#!/bin/sh

vaultwarden_dump() {
    sync_dir_sqlite /live/vaultwarden "$STAGE/vaultwarden" \
        --exclude='icon_cache' --exclude='tmp'
}

vaultwarden_restore() {
    restore_dir "$RESTORE_DIR/vaultwarden" /live/vaultwarden 0:0
}
