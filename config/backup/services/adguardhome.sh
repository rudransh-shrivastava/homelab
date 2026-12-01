#!/bin/sh
# Only conf/ is captured: work/ holds the query log, statistics and downloaded
# filter lists, which are large and rebuild themselves. Stop the container
# before restoring, because AdGuard Home rewrites AdGuardHome.yaml on startup
# and on every settings change.

adguardhome_dump() {
    sync_dir /live/adguardhome "$STAGE/adguardhome"
}

adguardhome_restore() {
    restore_dir "$RESTORE_DIR/adguardhome" /live/adguardhome 0:0
}
