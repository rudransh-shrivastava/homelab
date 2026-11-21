#!/bin/sh

readeck_dump() {
    sync_dir_sqlite /live/readeck "$STAGE/readeck"
}

readeck_restore() {
    restore_dir "$RESTORE_DIR/readeck" /live/readeck 0:0
}
