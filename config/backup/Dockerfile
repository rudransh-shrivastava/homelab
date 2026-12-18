# pg_dump/psql must match the Paperless Postgres server major; bump together.
FROM postgres:18-alpine@sha256:ff64c9e3bdf8e2120107d3559de8db314e8305f7e38c5105903c6295876738ff

RUN apk add --no-cache \
        restic \
        rclone \
        jq \
        kubectl \
        mariadb-client \
        sqlite \
        git \
        rsync \
        curl \
        tzdata

# /src is a host-owned read-only mount.
RUN git config --global --add safe.directory /src

COPY backup.sh restore.sh entrypoint.sh /usr/local/bin/
COPY lib.sh /usr/local/lib/backup/lib.sh
COPY services/ /usr/local/lib/backup/services/

RUN chmod +x /usr/local/bin/backup.sh /usr/local/bin/restore.sh /usr/local/bin/entrypoint.sh

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
