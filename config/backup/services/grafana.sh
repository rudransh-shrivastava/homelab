#!/bin/sh
# Grafana keeps dashboards, folders, versions, users and datasource settings in
# grafana.db. Back up that database only: installed plugins are large and are
# re-downloaded/reinstalled after a restore. Restore with Grafana stopped:
# replacing a live SQLite database is unsafe.

grafana_dump() {
    sqlite_dump /live/grafana/grafana.db "$STAGE/grafana/grafana.db"
}

grafana_restore() {
    mkdir -p /live/grafana
    chown 472:472 /live/grafana
    restore_file "$RESTORE_DIR/grafana/grafana.db" /live/grafana/grafana.db 472:472
}
