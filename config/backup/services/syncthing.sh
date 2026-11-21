#!/bin/sh
# index-v2 is rebuilt by rescanning folders after a restore

syncthing_dump() {
    sync_dir /live/syncthing-config "$STAGE/syncthing/config" \
        --exclude='index' --exclude='index-v2' --exclude='index-database' \
        --exclude='*.lock' --exclude='logs'
    sync_dir /live/brain "$STAGE/syncthing/brain"
}

syncthing_restore() {
    restore_dir "$RESTORE_DIR/syncthing/config" /live/syncthing-config 1000:1000
    restore_dir "$RESTORE_DIR/syncthing/brain"  /live/brain 1000:1000
}
