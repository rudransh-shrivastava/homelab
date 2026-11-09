#!/bin/sh
set -eu

STAMP="$(date -u +%Y%m%d-%H%M%S)"
WORK="/backup/${STAMP}"
mkdir -p "${WORK}"

echo "[backup] ${STAMP}: dumping database ${DB_NAME}"
DB_DUMP="${WORK}/firefly-db-${STAMP}.sql"
if ! mariadb-dump \
    -h "${DB_HOST}" -P "${DB_PORT:-3306}" \
    -u "${DB_USER}" -p"${DB_PASSWORD}" \
    --single-transaction --quick --routines --triggers \
    "${DB_NAME}" > "${DB_DUMP}"; then
    rm -f "${DB_DUMP}"
    echo "[backup] ${STAMP}: database dump FAILED" >&2
    exit 1
fi
gzip "${DB_DUMP}"

if ! gzip -t "${WORK}/firefly-db-${STAMP}.sql.gz"; then
    echo "[backup] ${STAMP}: database dump gzip check FAILED" >&2
    exit 1
fi
if ! zcat "${WORK}/firefly-db-${STAMP}.sql.gz" | tail -n 5 | grep -q 'Dump completed'; then
    echo "[backup] ${STAMP}: database dump is missing completion marker" >&2
    exit 1
fi

echo "[backup] ${STAMP}: archiving uploads"
tar -czf "${WORK}/firefly-upload-${STAMP}.tar.gz" -C /data upload

echo "[backup] ${STAMP}: copying config"
cp /config-src/docker-compose.yaml "${WORK}/docker-compose.yaml"
cp /config-src/.env "${WORK}/config.env"

echo "[backup] ${STAMP}: uploading to ${RCLONE_REMOTE}/${STAMP}"
rclone --config "${RCLONE_CONFIG}" copy "${WORK}" "${RCLONE_REMOTE}/${STAMP}"

echo "[backup] ${STAMP}: pruning remote older than ${KEEP_DAYS}d"
rclone --config "${RCLONE_CONFIG}" delete "${RCLONE_REMOTE}" --min-age "${KEEP_DAYS}d"
rclone --config "${RCLONE_CONFIG}" rmdirs "${RCLONE_REMOTE}" --leave-root || true

echo "[backup] ${STAMP}: pruning local older than ${KEEP_DAYS}d"
find /backup -mindepth 1 -maxdepth 1 -type d -mtime +"${KEEP_DAYS}" -exec rm -rf {} + || true

echo "[backup] ${STAMP}: done"
